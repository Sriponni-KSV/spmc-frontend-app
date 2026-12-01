import 'department_management_view.dart';
import 'operation_theatres_master_screen.dart';
import 'nurse_shift_master_screen.dart';
import 'regional_address_master_screen.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../core/routes/route_constants.dart';
import '../utils/app_theme.dart';
import '../utils/capitalize_formatter.dart';
import '../models/user_model.dart';
import '../widgets/custom_dropdown_search.dart';
import '../providers/auth_provider.dart';
import '../controllers/admin_controller.dart';
import '../widgets/admin_widgets.dart';
import 'dart:async';
import '../widgets/rbac_management.dart';
import '../widgets/access_denied_widget.dart';
import '../models/patient_model.dart';
import '../controllers/patient_controller.dart';
import 'new_patient_registration.dart';
import 'patients_view.dart';
import '../utils/logout_helper.dart';
import 'admin_appointment_management.dart';
import 'opd_management.dart';
import 'admin_staff_profile_view.dart';
import '../widgets/user_profile_dialog.dart';
import 'ipd_management.dart';
import 'ot_management.dart';
import '../utils/password_policy.dart';
import '../controllers/nurse_shift_controller.dart';
import 'icu_management_view.dart';
import 'inventory_management_view.dart';
import 'billing_management_view.dart';
import '../controllers/home_visit_controller.dart';
import '../services/home_visit_service.dart';
import '../models/home_visit_model.dart';
import 'home_visit_list_view.dart';
import 'home_visit_execution_screen.dart';
import '../services/api_service.dart';
import '../config/api_config.dart';
import '../config/admin_nav_config.dart';
import 'ipd_beds_catalog_view.dart';
import '../widgets/admin_billing_services_catalog_view.dart';
import '../widgets/admin_lab_tests_catalog_view.dart';
import '../widgets/admin_specializations_catalog_view.dart';
import '../widgets/admin_db_initialization_view.dart';
import '../utils/app_localizations.dart';
import '../widgets/app_top_bar_actions.dart';
import '../widgets/app_settings_dialog.dart';
import '../providers/language_provider.dart';
import '../utils/tamil_transliteration_helper.dart';
import '../controllers/notification_controller.dart';
import 'package:url_launcher/url_launcher.dart';
import '../widgets/admin_global_search_overlay.dart';
import '../utils/unsaved_changes_helper.dart';
import '../utils/sidebar_state.dart';
import '../utils/modal_history_observer.dart';

class AdminDashboardScreen extends StatefulWidget {
  final int initialIndex;
  final bool isRegisteringPatient;
  final PatientModel? existingPatient;
  final PatientModel? viewPatient;
  final UserModel? viewingStaffProfile;
  final int? selectedHomeVisitId;

  const AdminDashboardScreen({
    Key? key,
    this.initialIndex = 0,
    this.isRegisteringPatient = false,
    this.existingPatient,
    this.viewPatient,
    this.viewingStaffProfile,
    this.selectedHomeVisitId,
  }) : super(key: key);

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _selectedIndex = 0;
  final Set<String> _expandedNavGroups = {};
  final List<int> _tabHistory = [];
  bool _isRestoringHistory = false;
  String _selectedRoleFilter = 'All';
  String _selectedStatusFilter = 'All';
  final AdminController _adminController = AdminController();

  String _totalStaffCount = '--';
  String _totalPatientsCount = '--';
  String _todayAppointmentsCount = '--';
  String _activeHomeVisitsCount = '--';
  List<double> _weeklyStaffData = [0, 0, 0, 0, 0, 0, 0];
  String _selectedStaffOverviewFilter = 'This Week';
  int _selectedStaffOverviewDayIndex = (DateTime.now().weekday - 1).clamp(0, 6);
  List<UserModel> _allStaffList = [];
  bool _isLoadingDashboardStats = false;
  List<Map<String, dynamic>> _adminNotifications = [];
  bool _isLoadingNotifications = false;

  Future<List<UserModel>>? _staffFuture;
  Future<Map<String, dynamic>>? _rbacFuture;
  final ScrollController _verticalScrollController = ScrollController();
  final ScrollController _horizontalScrollController = ScrollController();
  final ScrollController _shiftAllocHorizontalScrollController =
      ScrollController();
  final FocusNode _mainFocusNode = FocusNode();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  List<PatientModel> _dbPatients = [];
  final PatientController _patientController = PatientController();
  bool _isRegisteringPatient = false;
  bool _isNavigatingBack = false;
  int _previousTabIndex = 0;
  PatientModel? _patientToComplete;
  PatientModel? _viewPatient;
  UserModel? _viewingStaffProfile;
  int? _selectedHomeVisitId;
  String _staffSearchQuery = '';
  int _staffCurrentPage = 0;
  final int _itemsPerPage = 10;
  final TextEditingController _staffSearchController = TextEditingController();

  final NurseShiftController _shiftCtrl = NurseShiftController();
  List<Map<String, dynamic>> _shifts = [];
  List<Map<String, dynamic>> _allocations = [];
  List<UserModel> _nurses = [];
  bool _isLoadingShifts = false;

  UserModel? _selectedAllocNurse;
  Map<String, dynamic>? _selectedAllocShift;
  String? _selectedAllocWard;
  DateTime? _selectedAllocDate;

  // History & Allocation Logs Filter State
  String _allocLogNurseFilter = 'All';
  DateTimeRange? _allocLogDateRangeFilter;
  DateTime? _allocLogWeekFilter;
  String _allocLogWeekPreset = 'All';
  String _allocLogViewMode = 'table'; // 'table' or 'timetable'
  DateTime _timetableCurrentWeekMonday = () {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
  }();
  String _allocLogSearchQuery = '';
  final TextEditingController _allocLogSearchCtrl = TextEditingController();

  List<Map<String, dynamic>> get _filteredAllocations {
    final seenIds = <dynamic>{};
    return _allocations.where((alloc) {
      // Defensive deduplication by allocation id
      if (alloc['id'] != null && !seenIds.add(alloc['id'])) {
        return false;
      }

      // 1. Nurse filter
      if (_allocLogNurseFilter != 'All') {
        final nurseName = alloc['nurse_name']?.toString() ?? '';
        if (nurseName != _allocLogNurseFilter) return false;
      }

      // 2. Date Range filter
      if (_allocLogDateRangeFilter != null) {
        if (alloc['allocation_date'] == null) return false;
        final allocDate = DateTime.tryParse(alloc['allocation_date'].toString());
        if (allocDate == null) return false;
        final allocDay = DateTime(allocDate.year, allocDate.month, allocDate.day);
        final startDay = DateTime(
          _allocLogDateRangeFilter!.start.year,
          _allocLogDateRangeFilter!.start.month,
          _allocLogDateRangeFilter!.start.day,
        );
        final endDay = DateTime(
          _allocLogDateRangeFilter!.end.year,
          _allocLogDateRangeFilter!.end.month,
          _allocLogDateRangeFilter!.end.day,
        );
        if (allocDay.isBefore(startDay) || allocDay.isAfter(endDay)) {
          return false;
        }
      }

      // 3. Week filter
      if (_allocLogWeekFilter != null) {
        if (alloc['allocation_date'] == null) return false;
        final allocDate = DateTime.tryParse(alloc['allocation_date'].toString());
        if (allocDate == null) return false;
        final allocDay = DateTime(allocDate.year, allocDate.month, allocDate.day);
        final weekStart = _allocLogWeekFilter!;
        final weekEnd = weekStart.add(const Duration(days: 6));
        if (allocDay.isBefore(weekStart) || allocDay.isAfter(weekEnd)) {
          return false;
        }
      }

      // 4. Search query
      if (_allocLogSearchQuery.trim().isNotEmpty) {
        final q = _allocLogSearchQuery.trim().toLowerCase();
        final nurseName = (alloc['nurse_name'] ?? '').toString().toLowerCase();
        final ward = (alloc['ward_type'] ?? '').toString().toLowerCase();
        final shift = (alloc['shift_name'] ?? '').toString().toLowerCase();
        if (!nurseName.contains(q) && !ward.contains(q) && !shift.contains(q)) {
          return false;
        }
      }

      return true;
    }).toList()
      ..sort((a, b) {
        // Deterministic sort: allocation_date DESC, start_time ASC, id ASC
        final dateA = a['allocation_date']?.toString() ?? '';
        final dateB = b['allocation_date']?.toString() ?? '';
        final dateCmp = dateB.compareTo(dateA);
        if (dateCmp != 0) return dateCmp;

        final timeA = a['start_time']?.toString() ?? '';
        final timeB = b['start_time']?.toString() ?? '';
        final timeCmp = timeA.compareTo(timeB);
        if (timeCmp != 0) return timeCmp;

        final idA = (a['id'] is int) ? a['id'] as int : int.tryParse(a['id']?.toString() ?? '0') ?? 0;
        final idB = (b['id'] is int) ? b['id'] as int : int.tryParse(b['id']?.toString() ?? '0') ?? 0;
        return idA.compareTo(idB);
      });
  }

  bool get _hasActiveAllocLogFilters {
    return _allocLogNurseFilter != 'All' ||
        _allocLogDateRangeFilter != null ||
        _allocLogWeekPreset != 'All' ||
        _allocLogSearchQuery.trim().isNotEmpty;
  }

  void _applyWeekPreset(String preset) {
    setState(() {
      _allocLogWeekPreset = preset;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final monday = today.subtract(Duration(days: today.weekday - 1));

      if (preset == 'This Week') {
        _allocLogWeekFilter = monday;
        _allocLogDateRangeFilter = null;
      } else if (preset == 'Last Week') {
        _allocLogWeekFilter = monday.subtract(const Duration(days: 7));
        _allocLogDateRangeFilter = null;
      } else if (preset == 'Next Week') {
        _allocLogWeekFilter = monday.add(const Duration(days: 7));
        _allocLogDateRangeFilter = null;
      } else {
        _allocLogWeekFilter = null;
      }
    });
  }

  void _resetAllocLogFilters() {
    setState(() {
      _allocLogNurseFilter = 'All';
      _allocLogDateRangeFilter = null;
      _allocLogWeekFilter = null;
      _allocLogWeekPreset = 'All';
      _allocLogSearchQuery = '';
      _allocLogSearchCtrl.clear();
    });
  }

  int _shiftManagementSubTab = 0; // 0 = Daily Allocations, 1 = Weekly Rosters
  List<Map<String, dynamic>> _rosters = [];
  DateTime _selectedRosterWeekStart = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  ).subtract(Duration(days: DateTime.now().weekday - 1));

  DateTime get _currentWeekStart {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return today.subtract(Duration(days: today.weekday - 1));
  }

  bool get _isPastRosterWeek {
    final selectedStart = DateTime(
      _selectedRosterWeekStart.year,
      _selectedRosterWeekStart.month,
      _selectedRosterWeekStart.day,
    );
    return selectedStart.isBefore(_currentWeekStart);
  }

  Future<void> _loadRosterData() async {
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedRosterWeekStart);
    try {
      final rostersList = await _shiftCtrl.fetchRosters(dateStr);
      if (mounted) {
        setState(() {
          _rosters = rostersList;
        });
      }
    } catch (e) {
      debugPrint('Error loading rosters: $e');
    }
  }

  Map<String, dynamic> _getWeeklyRoster(String ward, int shiftId) {
    final allocations = _rosters
        .where((r) => r['ward_type'] == ward && r['shift_id'] == shiftId)
        .toList();

    if (allocations.isEmpty) return <String, dynamic>{};

    final Map<int, List<Map<String, dynamic>>> nurseAllocations = {};
    for (final alloc in allocations) {
      final nurseId = alloc['nurse_id'];
      if (nurseId != null) {
        nurseAllocations.putIfAbsent(nurseId, () => []).add(alloc);
      }
    }

    // Preserve the assigned nurse for this weekly slot even if individual dates are deleted/modified
    Map<String, dynamic>? dominantRoster;
    int maxDays = 0;
    for (final entry in nurseAllocations.entries) {
      if (entry.value.length > maxDays) {
        maxDays = entry.value.length;
        dominantRoster = entry.value.first;
      }
    }

    if (dominantRoster != null && maxDays > 0) {
      return dominantRoster;
    }

    return <String, dynamic>{};
  }

  Future<void> _saveRosterEntry(
    int nurseId,
    int shiftId,
    String wardType,
  ) async {
    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedRosterWeekStart);

    // Optimistic UI update: instantly reflect the assigned nurse in the slot (0ms delay)
    final nurse = _nurses.firstWhere(
      (n) => n.id == nurseId,
      orElse: () => UserModel(id: nurseId, rawFullname: 'Nurse', email: '', role: 'Nurse'),
    );
    final shift = _shifts.firstWhere((s) => s['id'] == shiftId, orElse: () => {});

    final optimisticEntries = <Map<String, dynamic>>[];
    for (int day = 0; day < 7; day++) {
      optimisticEntries.add({
        'id': -1,
        'nurse_id': nurseId,
        'nurse_name': nurse.fullname,
        'shift_id': shiftId,
        'shift_name': shift['name'] ?? '',
        'ward_type': wardType,
        'allocation_date': dateStr,
      });
    }
    setState(() {
      _rosters.addAll(optimisticEntries);
    });

    try {
      await _shiftCtrl.saveRosterEntry(nurseId, shiftId, wardType, dateStr);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Roster entry saved successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
      // Partial background update without triggering full page reload
      await _loadRosterData();
      _shiftCtrl.fetchAllocations().then((allocs) {
        if (mounted) {
          setState(() => _allocations = List<Map<String, dynamic>>.from(allocs));
        }
      });
    } catch (e) {
      await _loadRosterData();
      rethrow;
    }
  }

  Future<void> _deleteRosterEntry(int id) async {
    // Optimistic removal: instantly remove from _rosters in UI (0ms delay)
    final target = _rosters.firstWhere((r) => r['id'] == id, orElse: () => {});
    final targetWard = target['ward_type'];
    final targetShiftId = target['shift_id'];

    if (targetWard != null && targetShiftId != null) {
      setState(() {
        _rosters.removeWhere(
          (r) => r['ward_type'] == targetWard && r['shift_id'] == targetShiftId,
        );
      });
    }

    try {
      await _shiftCtrl.deleteRosterEntry(id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Roster entry deleted successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
      // Partial background update without triggering full page reload
      await _loadRosterData();
      _shiftCtrl.fetchAllocations().then((allocs) {
        if (mounted) {
          setState(() => _allocations = List<Map<String, dynamic>>.from(allocs));
        }
      });
    } catch (e) {
      await _loadRosterData();
      final cleanMsg = e.toString().replaceAll('Exception: ', '').trim();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(cleanMsg.isNotEmpty ? cleanMsg : 'Error deleting roster.'),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _verticalScrollController.dispose();
    _horizontalScrollController.dispose();
    _shiftAllocHorizontalScrollController.dispose();
    _mainFocusNode.dispose();
    _staffSearchController.dispose();
    _medSearchController.dispose();
    _hvSearchController.dispose();
    _allocLogSearchCtrl.dispose();
    super.dispose();
  }

  void _syncExpandedGroupsForIndex(int index) {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    for (final section in AdminNavConfig.getCategorizedSections(user)) {
      for (final entry in section.entries) {
        if (entry.isGroup && entry.containsIndex(index)) {
          _expandedNavGroups.add(entry.groupKey!);
        }
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    _isRegisteringPatient = widget.isRegisteringPatient;
    _patientToComplete = widget.existingPatient;
    _viewPatient = widget.viewPatient;
    _viewingStaffProfile = widget.viewingStaffProfile;
    _syncExpandedGroupsForIndex(widget.initialIndex);
    _loadStaff();
    _loadRbacData();
    _fetchPatients();
    _fetchAdminNotifications();
    if (_selectedIndex == 8) {
      _loadShiftData();
    }
  }

  @override
  void didUpdateWidget(covariant AdminDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialIndex != oldWidget.initialIndex ||
        widget.isRegisteringPatient != oldWidget.isRegisteringPatient ||
        widget.existingPatient != oldWidget.existingPatient ||
        widget.viewPatient != oldWidget.viewPatient ||
        widget.viewingStaffProfile != oldWidget.viewingStaffProfile ||
        widget.selectedHomeVisitId != oldWidget.selectedHomeVisitId) {
      if ((widget.isRegisteringPatient && !oldWidget.isRegisteringPatient) ||
          (widget.viewPatient != null && oldWidget.viewPatient == null)) {
        _previousTabIndex = oldWidget.initialIndex;
      }
      if (!_isRestoringHistory &&
          widget.initialIndex != oldWidget.initialIndex) {
        if (_tabHistory.isEmpty || _tabHistory.last != oldWidget.initialIndex) {
          _tabHistory.add(oldWidget.initialIndex);
          if (_tabHistory.length > 20) {
            _tabHistory.removeAt(0);
          }
        }
      }
      _isRestoringHistory = false;
      _selectedIndex = widget.initialIndex;
      _syncExpandedGroupsForIndex(widget.initialIndex);
      _isRegisteringPatient = widget.isRegisteringPatient;
      _patientToComplete = widget.existingPatient;
      _viewPatient = widget.viewPatient;
      _viewingStaffProfile = widget.viewingStaffProfile;
      _selectedHomeVisitId = widget.selectedHomeVisitId;

      if (_selectedIndex == 1) {
        _staffFuture = _adminController.fetchStaff();
      }
      if (_selectedIndex == 8) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _loadShiftData();
        });
      }
    }
  }

  Future<bool> _confirmLeaveRegistration() async {
    if (!UnsavedChangesHelper.hasUnsavedChanges) {
      return true;
    }
    return DiscardDialogHelper.showDiscardWarningDialog(
      context,
      title: 'Discard Unsaved Changes?',
      message:
          'You are currently filling or editing the patient details. If you leave now, any unsaved inputs will be lost.\n\nDo you want to discard changes and leave?',
      confirmText: 'Discard & Leave',
      cancelText: 'Stay on Page',
    );
  }

  Future<void> _loadShiftData() async {
    if (!mounted) return;
    setState(() => _isLoadingShifts = true);
    try {
      final results = await Future.wait([
        _shiftCtrl.fetchShifts(),
        _shiftCtrl.fetchAllocations(),
        _adminController.fetchStaff(role: 'Nurse'),
      ]);
      if (mounted) {
        setState(() {
          _shifts = List<Map<String, dynamic>>.from(results[0]);
          _allocations = List<Map<String, dynamic>>.from(results[1]);
          _nurses = List<UserModel>.from(results[2]);
        });
      }
      await _loadRosterData();
    } catch (e) {
      debugPrint('Error loading shift data: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingShifts = false);
      }
    }
  }

  String _formatTo12Hour(String? timeStr) {
    if (timeStr == null || timeStr.isEmpty) return '--';
    try {
      final parts = timeStr.split(':');
      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);
      final ampm = hour >= 12 ? 'PM' : 'AM';
      final formattedHour = hour % 12 == 0 ? 12 : hour % 12;
      final formattedMinute = minute.toString().padLeft(2, '0');
      return '${formattedHour.toString().padLeft(2, '0')}:$formattedMinute $ampm';
    } catch (_) {
      return timeStr;
    }
  }

  Future<void> _fetchPatients() async {
    try {
      final patients = await _patientController.fetchPatients();
      if (mounted) setState(() => _dbPatients = patients);
    } catch (e) {
      debugPrint('Error fetching patients for search: $e');
    }
  }

  void _showSearchOverlay() {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Search',
      barrierColor: Colors.black.withOpacity(0.4),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (dialogCtx, anim1, anim2) {
        return AdminGlobalSearchOverlay(
          patients: _dbPatients,
          staff: _allStaffList,
          onNavigate: (route, index, {Object? extra}) {
            Navigator.of(dialogCtx).pop();
            if (!mounted) return;
            setState(() {
              _selectedIndex = index;
              _syncExpandedGroupsForIndex(index);
              _isRegisteringPatient = false;
              _patientToComplete = null;
              _viewPatient = extra is PatientModel ? extra : null;
              _viewingStaffProfile = extra is UserModel ? extra : null;
            });
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                context.go(route, extra: extra);
              }
            });
          },
        );
      },
      transitionBuilder: (context, anim1, anim2, child) {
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

  Future<void> _loadDashboardStats() async {
    if (!mounted) return;
    setState(() => _isLoadingDashboardStats = true);
    try {
      final stats = await _adminController.fetchDashboardStats();
      if (mounted) {
        setState(() {
          _totalStaffCount = stats['totalStaff']?.toString() ?? '--';
          _totalPatientsCount = stats['totalPatients']?.toString() ??
              stats['activeSessions']?.toString() ??
              '--';
          _todayAppointmentsCount = stats['todayAppointments']?.toString() ?? '--';
          _activeHomeVisitsCount = stats['activeHomeVisits']?.toString() ?? '--';
          if (stats['weeklyStaffOverview'] != null &&
              stats['weeklyStaffOverview'] is List) {
            final List list = stats['weeklyStaffOverview'];
            _weeklyStaffData =
                list.map((e) => (e as num).toDouble()).toList();
          }
        });
      }
    } catch (e) {
      debugPrint('Error loading dashboard stats: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingDashboardStats = false);
      }
    }
  }

  void _loadStaff() async {
    final future = _adminController.fetchStaff();
    setState(() {
      _staffFuture = future;
    });
    try {
      final staff = await future;
      if (mounted) {
        setState(() {
          _allStaffList = staff;
        });
        _computeWeeklyStaffData(staff);
      }
    } catch (_) {}
    _loadDashboardStats();
  }

  bool _isUserOnDutyOnDay(UserModel u, String day) {
    if (u.status.toLowerCase() != 'active') return false;
    final d = day.toLowerCase();

    if (u.role.toLowerCase() == 'doctor') {
      final avail = u.availableDays;
      final off = u.weeklyOffDays;
      if (avail != null && avail.isNotEmpty) {
        return avail.any((x) => x.toLowerCase().startsWith(d));
      } else if (off != null && off.isNotEmpty) {
        return !off.any((x) => x.toLowerCase().startsWith(d));
      } else {
        return d != 'sun';
      }
    } else if (u.role.toLowerCase() == 'nurse') {
      final working = u.workingDays;
      final off = u.weeklyOffDays;
      if (working != null && working.isNotEmpty) {
        return working.any((x) => x.toLowerCase().startsWith(d));
      } else if (off != null && off.isNotEmpty) {
        return !off.any((x) => x.toLowerCase().startsWith(d));
      } else {
        return d != 'sun';
      }
    } else {
      final off = u.weeklyOffDays;
      if (off != null && off.isNotEmpty) {
        return !off.any((x) => x.toLowerCase().startsWith(d));
      } else {
        return d != 'sun';
      }
    }
  }

  String _getUserOffReason(UserModel u, String day) {
    final d = day.toLowerCase();
    if (u.status.toLowerCase() != 'active') return 'Account Inactive';
    if (d == 'sun') return 'Sunday Hospital Routine Off';

    if (u.role.toLowerCase() == 'doctor') {
      final avail = u.availableDays;
      final off = u.weeklyOffDays;
      if (avail != null && avail.isNotEmpty) {
        return 'Available on ${avail.join(", ")} only';
      } else if (off != null && off.isNotEmpty) {
        return 'Scheduled Weekly Off';
      }
    } else if (u.role.toLowerCase() == 'nurse') {
      final working = u.workingDays;
      final off = u.weeklyOffDays;
      if (working != null && working.isNotEmpty) {
        return 'Available on ${working.join(", ")} only';
      } else if (off != null && off.isNotEmpty) {
        return 'Scheduled Weekly Off';
      }
    } else {
      final off = u.weeklyOffDays;
      if (off != null && off.isNotEmpty) {
        return 'Scheduled Weekly Off';
      }
    }
    return 'Off Duty';
  }

  void _computeWeeklyStaffData(List<UserModel> staff) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final activeStaff = staff
        .where((u) => u.status.toLowerCase() == 'active')
        .toList();
    final counts = days.map((day) {
      int count = 0;
      for (final u in activeStaff) {
        if (_isUserOnDutyOnDay(u, day)) count++;
      }
      return count.toDouble();
    }).toList();

    if (mounted) {
      setState(() {
        _weeklyStaffData = counts;
      });
    }
  }

  List<double> _getFilteredWeeklyStaffData() {
    if (_allStaffList.isEmpty) {
      return _weeklyStaffData.isNotEmpty
          ? _weeklyStaffData
          : [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0];
    }

    final activeStaff = _allStaffList
        .where((u) => u.status.toLowerCase() == 'active')
        .where((u) {
          if (_selectedStaffOverviewFilter == 'Doctors') {
            return u.role.toLowerCase() == 'doctor';
          } else if (_selectedStaffOverviewFilter == 'Nurses') {
            return u.role.toLowerCase() == 'nurse';
          } else if (_selectedStaffOverviewFilter == 'Admin & Support') {
            return u.role.toLowerCase() != 'doctor' &&
                u.role.toLowerCase() != 'nurse';
          }
          return true; // 'This Week' (All Staff)
        })
        .toList();

    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days.map((day) {
      int count = 0;
      for (final u in activeStaff) {
        if (_isUserOnDutyOnDay(u, day)) count++;
      }
      return count.toDouble();
    }).toList();
  }

  Map<String, dynamic> _getDayStaffBreakdown(int dayIndex) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final day = days[dayIndex.clamp(0, 6)];

    final activeStaff = _allStaffList
        .where((u) => u.status.toLowerCase() == 'active')
        .toList();

    final onDutyDoctors = <UserModel>[];
    final onDutyNurses = <UserModel>[];
    final onDutySupport = <UserModel>[];
    final offDutyStaff = <UserModel>[];

    for (final u in activeStaff) {
      if (_isUserOnDutyOnDay(u, day)) {
        if (u.role.toLowerCase() == 'doctor') {
          onDutyDoctors.add(u);
        } else if (u.role.toLowerCase() == 'nurse') {
          onDutyNurses.add(u);
        } else {
          onDutySupport.add(u);
        }
      } else {
        offDutyStaff.add(u);
      }
    }

    return {
      'day': day,
      'totalOnDuty': onDutyDoctors.length + onDutyNurses.length + onDutySupport.length,
      'totalOffDuty': offDutyStaff.length,
      'totalActive': activeStaff.length,
      'doctors': onDutyDoctors,
      'nurses': onDutyNurses,
      'support': onDutySupport,
      'offDuty': offDutyStaff,
    };
  }

  void _loadRbacData() {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    if (user?.role == 'Super Admin' ||
        (user?.hasPermission('manage_rbac') ?? false) ||
        (user?.hasPermission('manage_users') ?? false)) {
      setState(() {
        _rbacFuture = _adminController.fetchRbacData();
      });
    }
  }

  void _showAddUserDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AddUserDialog(),
    ).then((_) => _loadStaff()); // Refresh list after dialog closes
  }

  void _showEditDialog(BuildContext context, UserModel user) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => EditStaffDialog(
        user: user,
        onSaved: _loadStaff,
      ),
    );
  }

  void _showDeleteConfirmation(BuildContext context, UserModel user) {
    showDialog(
      context: context,
      builder: (ctx) {
        bool isDeleting = false;
        return StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
            title: const Text(
              'Delete Staff',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            content: SizedBox(
              width: 440,
              child: RichText(
                softWrap: true,
                text: TextSpan(
                  style: const TextStyle(color: Colors.black87, fontSize: 15),
                  children: [
                    const TextSpan(text: 'Are you sure you want to permanently delete '),
                    TextSpan(
                      text: user.fullname,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const TextSpan(
                      text:
                          '? This will permanently remove this staff member and all associated records from the database. This action cannot be undone.',
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              OutlinedButton(
                onPressed: isDeleting ? null : () => Navigator.pop(ctx),
                style: AppTheme.cancelButton,
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: isDeleting
                    ? null
                    : () async {
                        setDialogState(() => isDeleting = true);
                        try {
                          await _adminController.deleteStaff(user.id);
                          if (mounted) {
                            Navigator.pop(ctx);
                            _loadStaff();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('${user.fullname} permanently deleted.'),
                                backgroundColor: Colors.green.shade600,
                              ),
                            );
                          }
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(e.toString()),
                                backgroundColor: Colors.redAccent,
                              ),
                            );
                          }
                        } finally {
                          if (mounted) setDialogState(() => isDeleting = false);
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(120, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 14,
                  ),
                ),
                child: isDeleting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text('Delete'),
              ),
            ],
          ),
        );
      },
    );
  }

  void _safeGoRoute(String route, {Object? extra}) {
    if (!mounted) return;
    try {
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        router.go(route, extra: extra);
      } else {
        setState(() {
          _isRegisteringPatient = false;
          _patientToComplete = null;
          _viewPatient = null;
          _viewingStaffProfile = null;
          _selectedHomeVisitId = null;
          _selectedIndex = route == AppRoutes.adminPatients ? 2 : 0;
        });
      }
    } catch (e) {
      debugPrint('Safe navigation fallback triggered for $route: $e');
      if (!mounted) return;
      setState(() {
        _isRegisteringPatient = false;
        _patientToComplete = null;
        _viewPatient = null;
        _viewingStaffProfile = null;
        _selectedHomeVisitId = null;
        _selectedIndex = 0;
      });
      try {
        GoRouter.maybeOf(context)?.go(AppRoutes.adminDashboard);
      } catch (_) {}
    }
  }

  void _handleRegistrationBack() {
    if (_isNavigatingBack || !mounted) return;
    _isNavigatingBack = true;
    try {
      UnsavedChangesHelper.clear();
      if (Navigator.maybeOf(context)?.canPop() ?? false) {
        Navigator.of(context).pop();
        return;
      }
      final patientToReturn = _patientToComplete;
      setState(() {
        _isRegisteringPatient = false;
        _patientToComplete = null;
        if (patientToReturn != null && patientToReturn.id != null) {
          _viewPatient = patientToReturn;
        }
      });
      if (patientToReturn != null && patientToReturn.id != null) {
        _safeGoRoute(AppRoutes.adminViewPatient, extra: patientToReturn);
      } else if (_previousTabIndex == 0 && !widget.isRegisteringPatient) {
        _safeGoRoute(AppRoutes.adminDashboard);
      } else {
        _safeGoRoute(AppRoutes.adminPatients);
      }
      _fetchPatients();
    } finally {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _isNavigatingBack = false;
      });
    }
  }

  void _handleAdminBack() {
    if (_isNavigatingBack || !mounted) return;
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      _scaffoldKey.currentState?.closeDrawer();
      return;
    }
    _isNavigatingBack = true;
    try {
      if (Navigator.maybeOf(context)?.canPop() ?? false) {
        Navigator.of(context).pop();
        return;
      }
      if (_viewingStaffProfile != null) {
        setState(() => _viewingStaffProfile = null);
        _safeGoRoute(AppRoutes.adminUsers);
        return;
      }
      if (_isRegisteringPatient) {
        _handleRegistrationBack();
        return;
      }
      if (_viewPatient != null) {
        setState(() => _viewPatient = null);
        _safeGoRoute(AppRoutes.adminPatients);
        return;
      }
      if (_selectedHomeVisitId != null) {
        setState(() => _selectedHomeVisitId = null);
        _safeGoRoute(AppRoutes.adminHomeVisits);
        return;
      }
      if (_tabHistory.isNotEmpty) {
        final previousIndex = _tabHistory.removeLast();
        _isRestoringHistory = true;
        _navigateAdminByIndex(previousIndex);
        return;
      }
      if (_selectedIndex != 0) {
        setState(() => _selectedIndex = 0);
        _safeGoRoute(AppRoutes.adminDashboard);
      }
    } finally {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _isNavigatingBack = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = MediaQuery.of(context).size.width < 900;
    final bool isAtRootDashboard = _selectedIndex == 0 &&
        !_isRegisteringPatient &&
        _viewingStaffProfile == null &&
        _viewPatient == null &&
        _selectedHomeVisitId == null;

    return PopScope(
      canPop: isAtRootDashboard,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        _handleAdminBack();
      },
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: AppTheme.getBackgroundColor(context),
        drawer: isMobile
            ? Drawer(child: _buildSidebar(context, isMobile: true))
            : null,
        body: SafeArea(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Sidebar (only on desktop)
              if (!isMobile) _buildSidebar(context, isMobile: false),

              // Main Content Area
              Expanded(
                child: Column(
                  children: [
                    if (_selectedIndex != 0) _buildHeader(context, isMobile),
                    Expanded(
                      child: ClipRRect(child: _buildBodyContent(isMobile)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBodyContent(bool isMobile) {
    final user = Provider.of<AuthProvider>(context, listen: false).user;

    if (_viewingStaffProfile != null) {
      return AdminStaffProfileView(
        user: _viewingStaffProfile!,
        onBack: () {
          setState(() => _viewingStaffProfile = null);
          _safeGoRoute(AppRoutes.adminUsers);
        },
      );
    }

    if (_isRegisteringPatient) {
      return NewPatientRegistrationView(
        key: ValueKey('admin_reg_${_patientToComplete?.id ?? 'new'}'),
        existingPatient: _patientToComplete,
        onBack: _handleRegistrationBack,
      );
    }

    switch (_selectedIndex) {
      case 0:
        return _buildControlPanel(isMobile);
      case 1:
        if (user?.hasPermission('manage_users') ?? false) {
          return _buildStaffManagement(isMobile);
        }
        return const AccessDeniedWidget();
      case 2:
        if (user?.hasPermission('view_patients') ?? false) {
          return AdminPatientManagementWrapper(
            onRegister: ([prefilledPatient]) =>
                context.go(AppRoutes.adminNewPatient, extra: prefilledPatient),
            onCompleteProfile: (patient) =>
                context.go(AppRoutes.adminEditPatient, extra: patient),
            viewPatient: _viewPatient,
          );
        }
        return const AccessDeniedWidget();
      case 3:
        if (user?.hasPermission('manage_rbac') ?? false) {
          return RbacManagementWidget(isMobile: isMobile);
        }
        return const AccessDeniedWidget();
      case 4:
        if (user?.hasPermission('book_appointment') ?? false) {
          return const AdminAppointmentManagement();
        }
        return const AccessDeniedWidget();
      case 5:
        if ((user?.hasPermission('opd_assistance') ?? false) ||
            (user?.hasPermission('conduct_consultations') ?? false)) {
          return OPDManagementScreen(isMobile: isMobile);
        }
        return const AccessDeniedWidget();
      case 6:
        if ((user?.hasPermission('ipd_doctor_rounds') ?? false) ||
            (user?.hasPermission('ipd_nursing_care') ?? false) ||
            (user?.hasPermission('ipd_admission_counter') ?? false)) {
          return IPDManagementScreen(isMobile: isMobile);
        }
        return const AccessDeniedWidget();
      case 7:
        if ((user?.hasPermission('ot_surgeries') ?? false) ||
            (user?.hasPermission('ot_anaesthesia_pac') ?? false) ||
            (user?.hasPermission('ot_who_checklist') ?? false) ||
            (user?.hasPermission('ot_nursing_consumables') ?? false)) {
          return OTManagementScreen(isMobile: isMobile);
        }
        return const AccessDeniedWidget();
      case 8:
        if (user?.hasPermission('manage_shifts') ?? false) {
          return _buildShiftManagement(isMobile);
        }
        return const AccessDeniedWidget();
      case 9:
        if (user?.role == 'Admin' || user?.role == 'Super Admin') {
          return ICUManagementView(isMobile: isMobile);
        }
        return const AccessDeniedWidget();
      case 10:
        if ((user?.hasPermission('op_billing') ?? false) ||
            (user?.hasPermission('ipd_billing_settlement') ?? false)) {
          return Localizations.override(
            context: context,
            locale: const Locale('en'),
            child: const BillingManagementView(),
          );
        }
        return const AccessDeniedWidget();
      case 11:
        if (user?.hasPermission('manage_catalogs') ?? false) {
          return InventoryManagementView(
            isMobile: isMobile,
            isFoodStockOnly: true,
          );
        }
        return const AccessDeniedWidget();
      case 12:
        if (user?.hasPermission('home_visit_care') ?? false) {
          return _buildAdminHomeVisitCare(isMobile);
        }
        return const AccessDeniedWidget();
      case 13:
        if (user?.hasPermission('manage_catalogs') ?? false) {
          return _buildMedicationCatalog(isMobile);
        }
        return const AccessDeniedWidget();
      case 14:
        if (user?.hasPermission('manage_catalogs') ?? false) {
          return _buildHomeVisitConsumablesCatalog(isMobile);
        }
        return const AccessDeniedWidget();
      case 15:
        if (user?.hasPermission('manage_catalogs') ?? false) {
          return _buildCarriedKitItemsCatalog(isMobile);
        }
        return const AccessDeniedWidget();
      case 16:
        if (user?.hasPermission('manage_catalogs') ?? false) {
          return IpdBedsCatalogView(isMobile: isMobile);
        }
        return const AccessDeniedWidget();
      case 17:
        if (user?.hasPermission('manage_catalogs') ?? false) {
          return AdminBillingServicesCatalogView(isMobile: isMobile);
        }
        return const AccessDeniedWidget();
      case 18:
        if (user?.hasPermission('manage_catalogs') ?? false) {
          return AdminLabTestsCatalogView(isMobile: isMobile);
        }
        return const AccessDeniedWidget();
      case 19:
        if (user?.hasPermission('manage_catalogs') ?? false) {
          return AdminSpecializationsCatalogView(isMobile: isMobile);
        }
        return const AccessDeniedWidget();
      case 20:
        if (user?.role == 'Super Admin' ||
            (user?.hasPermission('manage_catalogs') ?? false)) {
          return AdminDbInitializationView(isMobile: isMobile);
        }
        return const AccessDeniedWidget();
      case 21:
        if (user?.hasPermission('manage_catalogs') ?? false) {
          return DepartmentManagementView(isMobile: isMobile);
        }
        return const AccessDeniedWidget();
      case 22:
        if (user?.role == 'Admin' || user?.role == 'Super Admin') {
          return OperationTheatresMasterScreen(isMobile: isMobile);
        }
        return const AccessDeniedWidget();
      case 23:
        if (user?.role == 'Admin' || user?.role == 'Super Admin') {
          return NurseShiftMasterScreen(isMobile: isMobile);
        }
        return const AccessDeniedWidget();
      case 24:
        if (user?.role == 'Admin' || user?.role == 'Super Admin') {
          return RegionalAddressMasterScreen(isMobile: isMobile);
        }
        return const AccessDeniedWidget();

      default:
        return _buildControlPanel(isMobile);
    }
  }

  Widget _buildControlPanel(bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Fixed Top Bar
        Container(
          padding: EdgeInsets.fromLTRB(
            isMobile ? 16 : 24,
            isMobile ? 14 : 20,
            isMobile ? 16 : 24,
            10,
          ),
          color: Colors.transparent,
          child: _buildBannerTopBar(context, isMobile),
        ),
        // Scrollable Content
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 16.0 : 24.0,
              vertical: 16.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildGreeting(),
                const SizedBox(height: 24),
                _buildStatsRow(isMobile),
                const SizedBox(height: 24),
                if (isMobile) ...[
                  _buildStaffOverviewChart(true),
                  const SizedBox(height: 24),
                  _buildQuickActions(isMobile),
                  const SizedBox(height: 24),
                  _buildAlertsSection(true),
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 1,
                        child: Column(
                          children: [
                            _buildStaffOverviewChart(),
                          ],
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        flex: 1,
                        child: Column(
                          children: [
                            _buildQuickActions(false),
                            const SizedBox(height: 24),
                            _buildAlertsSection(false),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStaffManagement(bool isMobile) {
    return FutureBuilder<List<UserModel>>(
      future: _staffFuture,
      builder: (context, snapshot) {
        List<UserModel> allStaff = snapshot.data ?? [];

        List<UserModel> searchedStaff = allStaff;
        if (_staffSearchQuery.trim().isNotEmpty) {
          final query = _staffSearchQuery.toLowerCase();
          searchedStaff = allStaff.where((u) {
            return u.fullname.toLowerCase().contains(query) ||
                u.email.toLowerCase().contains(query) ||
                u.role.toLowerCase().contains(query) ||
                (u.specialization?.toLowerCase().contains(query) ?? false) ||
                (u.staffUniqueId?.toLowerCase().contains(query) ?? false);
          }).toList();
        }

        List<UserModel> filtered = searchedStaff.where((u) {
          final matchesRole =
              _selectedRoleFilter == 'All' || u.role == _selectedRoleFilter;
          final matchesStatus =
              _selectedStatusFilter == 'All' ||
              u.status.toLowerCase() == _selectedStatusFilter.toLowerCase();
          return matchesRole && matchesStatus;
        }).toList();

        return Column(
          children: [
            // ── Header: Title + Register Button ──
            Container(
              padding: EdgeInsets.fromLTRB(
                isMobile ? 16 : 24,
                isMobile ? 16 : 24,
                isMobile ? 16 : 24,
                0,
              ),
              child: isMobile
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Staff Management',
                          style: Theme.of(context).textTheme.displayLarge,
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'View and manage healthcare staff members',
                          style: TextStyle(
                            color: AppTheme.textSecondaryColor,
                            fontSize: 13,
                          ),
                        ),
                        if (Provider.of<AuthProvider>(
                              context,
                              listen: false,
                            ).user?.hasPermission('manage_users') ??
                            false) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => _showAddUserDialog(context),
                              icon: const Icon(
                                Icons.person_add_outlined,
                                size: 18,
                              ),
                              label: const Text(
                                'Register Staff',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.dangerColor,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                minimumSize: const Size(0, 48),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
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
                                'Staff Management',
                                style: Theme.of(context).textTheme.displayLarge,
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'View and manage healthcare staff members',
                                style: TextStyle(
                                  color: AppTheme.textSecondaryColor,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (Provider.of<AuthProvider>(
                              context,
                              listen: false,
                            ).user?.hasPermission('manage_users') ??
                            false) ...[
                          const SizedBox(width: 12),
                          ElevatedButton.icon(
                            onPressed: () => _showAddUserDialog(context),
                            icon: const Icon(
                              Icons.person_add_outlined,
                              size: 18,
                            ),
                            label: const Text(
                              'Register Staff',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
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
                      ],
                    ),
            ),

            const SizedBox(height: 20),

            // ── Search Bar ──
            Container(
              padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
              margin: const EdgeInsets.only(bottom: 12),
              height: 48,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppTheme.borderColor),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    const Icon(
                      Icons.search,
                      size: 20,
                      color: AppTheme.textSecondaryColor,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _staffSearchController,
                        onChanged: (v) => setState(() {
                          _staffSearchQuery = v;
                          _staffCurrentPage = 0;
                        }),
                        decoration: const InputDecoration(
                          hintText:
                              'Search staff by name, email, specialization or role...',
                          hintStyle: TextStyle(
                            fontSize: 13,
                            color: AppTheme.textSecondaryColor,
                          ),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    if (_staffSearchQuery.isNotEmpty)
                      IconButton(
                        icon: const Icon(
                          Icons.clear,
                          size: 20,
                          color: AppTheme.textSecondaryColor,
                        ),
                        onPressed: () {
                          _staffSearchController.clear();
                          setState(() {
                            _staffSearchQuery = '';
                            _staffCurrentPage = 0;
                          });
                        },
                      ),
                  ],
                ),
              ),
            ),

            // ── Role & Status Filters Row ──
            Container(
              padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
              alignment: Alignment.centerLeft,
              child: FutureBuilder<Map<String, dynamic>>(
                future: _rbacFuture,
                builder: (context, rbacSnapshot) {
                  final currentUser = Provider.of<AuthProvider>(
                    context,
                    listen: false,
                  ).user;

                  final Set<String> rolesSet = {
                    'All',
                    if (currentUser?.role != 'Admin') 'Super Admin',
                    'Admin',
                    'Doctor',
                    'Nurse',
                    'Anaesthetist',
                    'Front Desk',
                    'Lab',
                    'Pharmacy',
                  };

                  for (final staff in allStaff) {
                    if (staff.role.isNotEmpty) {
                      if (currentUser?.role == 'Admin' &&
                          staff.role == 'Super Admin') {
                        continue;
                      }
                      rolesSet.add(staff.role);
                    }
                  }

                  if (rbacSnapshot.hasData) {
                    final rolesList =
                        rbacSnapshot.data!['roles'] as List<dynamic>? ?? [];
                    for (final r in rolesList) {
                      final rName = r['role_name'].toString();
                      if (currentUser?.role == 'Admin' &&
                          rName == 'Super Admin') {
                        continue;
                      }
                      rolesSet.add(rName);
                    }
                  }

                  final orderedRoles = [
                    'All',
                    'Super Admin',
                    'Admin',
                    'Doctor',
                    'Nurse',
                    'Anaesthetist',
                    'Front Desk',
                    'Lab',
                    'Pharmacy',
                  ];

                  final filterRoles = rolesSet.toList();
                  filterRoles.sort((a, b) {
                    int indexA = orderedRoles.indexOf(a);
                    int indexB = orderedRoles.indexOf(b);
                    if (indexA != -1 && indexB != -1) {
                      return indexA.compareTo(indexB);
                    }
                    if (indexA != -1) return -1;
                    if (indexB != -1) return 1;
                    return a.compareTo(b);
                  });

                  return Row(
                    children: [
                      // Role Filter Pills
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: filterRoles.map((role) {
                                final isActive = _selectedRoleFilter == role;
                                final count = role == 'All'
                                    ? allStaff.length
                                    : allStaff
                                          .where((u) => u.role == role)
                                          .length;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(20),
                                    onTap: () => setState(() {
                                      _selectedRoleFilter = role;
                                      _staffCurrentPage = 0;
                                    }),
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 200,
                                      ),
                                      padding: EdgeInsets.symmetric(
                                        horizontal: isMobile ? 14 : 18,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isActive
                                            ? AppTheme.primaryColor
                                            : Colors.white,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: isActive
                                              ? AppTheme.primaryColor
                                              : AppTheme.borderColor,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            role,
                                            style: TextStyle(
                                              color: isActive
                                                  ? Colors.white
                                                  : AppTheme.textSecondaryColor,
                                              fontWeight: isActive
                                                  ? FontWeight.bold
                                                  : FontWeight.w500,
                                              fontSize: 13,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isActive
                                                  ? Colors.white.withValues(
                                                      alpha: 0.2,
                                                    )
                                                  : AppTheme.backgroundColor,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              '$count',
                                              style: TextStyle(
                                                color: isActive
                                                    ? Colors.white
                                                    : AppTheme
                                                          .textSecondaryColor,
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 12),

                      // Status / Availability Dropdown Filter on the Same Row
                      Container(
                        height: 42,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: _selectedStatusFilter != 'All'
                              ? AppTheme.primaryColor.withValues(alpha: 0.08)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _selectedStatusFilter != 'All'
                                ? AppTheme.primaryColor
                                : AppTheme.borderColor,
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedStatusFilter,
                            icon: const Padding(
                              padding: EdgeInsets.only(left: 6),
                              child: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 18,
                                color: AppTheme.textSecondaryColor,
                              ),
                            ),
                            borderRadius: BorderRadius.circular(12),
                            dropdownColor: Colors.white,
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimaryColor,
                            ),
                            onChanged: (newStatus) {
                              if (newStatus != null) {
                                setState(() {
                                  _selectedStatusFilter = newStatus;
                                  _staffCurrentPage = 0;
                                });
                              }
                            },
                            items: ['All', 'Active', 'Inactive', 'Suspended']
                                .map((status) {
                                  Color dotColor = AppTheme.textSecondaryColor;
                                  if (status == 'Active')
                                    dotColor = Colors.green;
                                  if (status == 'Inactive')
                                    dotColor = Colors.grey;
                                  if (status == 'Suspended')
                                    dotColor = Colors.red;

                                  return DropdownMenuItem<String>(
                                    value: status,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (status != 'All') ...[
                                          Container(
                                            width: 8,
                                            height: 8,
                                            decoration: BoxDecoration(
                                              color: dotColor,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                        ],
                                        Text(
                                          status == 'All'
                                              ? 'Status: All'
                                              : status,
                                          style: TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 13,
                                            fontWeight:
                                                status == _selectedStatusFilter
                                                ? FontWeight.bold
                                                : FontWeight.w500,
                                            color: AppTheme.textPrimaryColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                })
                                .toList(),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),

            const SizedBox(height: 16),

            // ── Content Area ──
            Expanded(
              child: ClipRRect(
                child: _buildStaffContent(snapshot, filtered, isMobile),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildStaffContent(
    AsyncSnapshot<List<UserModel>> snapshot,
    List<UserModel> staff,
    bool isMobile,
  ) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Center(child: CircularProgressIndicator());
    }
    if (snapshot.hasError) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
            const SizedBox(height: 12),
            const Text(
              'Failed to load staff data',
              style: TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${snapshot.error}',
              style: const TextStyle(
                color: AppTheme.textSecondaryColor,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _loadStaff,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    if (staff.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.people_outline,
              color: AppTheme.textSecondaryColor.withOpacity(0.4),
              size: 64,
            ),
            const SizedBox(height: 12),
            const Text(
              'No staff found',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              _selectedRoleFilter == 'All'
                  ? 'Register your first staff member.'
                  : 'No $_selectedRoleFilter found.',
              style: const TextStyle(
                color: AppTheme.textSecondaryColor,
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    }

    final totalStaff = staff.length;
    final totalPages = (totalStaff / _itemsPerPage).ceil();

    if (_staffCurrentPage >= totalPages && totalPages > 0) {
      _staffCurrentPage = totalPages - 1;
    }
    if (_staffCurrentPage < 0) _staffCurrentPage = 0;

    final paginatedStaff = staff
        .skip(_staffCurrentPage * _itemsPerPage)
        .take(_itemsPerPage)
        .toList();

    if (isMobile) {
      return Column(
        children: [
          Expanded(child: _buildStaffCards(paginatedStaff)),
          if (totalPages > 1) ...[
            const Divider(height: 1),
            _buildStaffPaginationControls(totalPages, true),
          ],
        ],
      );
    }
    return Column(
      children: [
        Expanded(child: _buildStaffTable(paginatedStaff, isMobile)),
        if (totalPages > 1) ...[
          const Divider(height: 1),
          _buildStaffPaginationControls(totalPages, false),
        ],
      ],
    );
  }

  Widget _buildStaffContentOriginal(
    AsyncSnapshot<List<UserModel>> snapshot,
    List<UserModel> staff,
    bool isMobile,
  ) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Center(child: CircularProgressIndicator());
    }
    if (snapshot.hasError) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
            const SizedBox(height: 12),
            const Text(
              'Failed to load staff data',
              style: TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${snapshot.error}',
              style: const TextStyle(
                color: AppTheme.textSecondaryColor,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _loadStaff,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    if (staff.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.people_outline,
              color: AppTheme.textSecondaryColor.withOpacity(0.4),
              size: 64,
            ),
            const SizedBox(height: 12),
            const Text(
              'No staff found',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              _selectedRoleFilter == 'All'
                  ? 'Register your first staff member.'
                  : 'No $_selectedRoleFilter found.',
              style: const TextStyle(
                color: AppTheme.textSecondaryColor,
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    }

    if (isMobile) {
      return _buildStaffCards(staff);
    }
    return _buildStaffTable(staff, isMobile);
  }

  Widget _buildStaffTable(List<UserModel> staff, bool isMobile) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      decoration: AppTheme.cardDecoration,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Scrollbar(
              controller: _verticalScrollController,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _verticalScrollController,
                scrollDirection: Axis.vertical,
                child: SingleChildScrollView(
                  controller: _horizontalScrollController,
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: constraints.maxWidth),
                    child: DataTable(
                      horizontalMargin: 24,
                      columnSpacing: 32,
                      headingRowHeight: 56,
                      dataRowMinHeight: 60,
                      dataRowMaxHeight: 68,
                      headingRowColor: WidgetStateProperty.resolveWith(
                        (states) => AppTheme.getTableHeadingRowColor(context),
                      ),
                      headingTextStyle: AppTheme.tableHeadingTextStyle(context),
                      columns: [
                        AppTheme.dataColumnHeader(context: context, label: 'S.No', icon: Icons.tag),
                        AppTheme.dataColumnHeader(context: context, label: 'Staff ID', icon: Icons.badge_outlined),
                        AppTheme.dataColumnHeader(context: context, label: 'Name', icon: Icons.person_outline),
                        AppTheme.dataColumnHeader(context: context, label: 'Role', icon: Icons.work_outline),
                        if (_selectedRoleFilter == 'Doctor')
                          AppTheme.dataColumnHeader(context: context, label: 'Specialization', icon: Icons.medical_services_outlined),
                        AppTheme.dataColumnHeader(context: context, label: 'Status', icon: Icons.verified_outlined),
                        AppTheme.dataColumnHeader(context: context, label: 'Actions', icon: Icons.settings_outlined),
                      ],
                      rows: staff.asMap().entries.map((entry) {
                        final index = entry.key;
                        final user = entry.value;
                        Color roleColor;
                        switch (user.role) {
                          case 'Doctor':
                            roleColor = const Color(0xFF6366F1);
                            break;
                          case 'Nurse':
                            roleColor = const Color(0xFF14B8A6);
                            break;
                          case 'Admin':
                            roleColor = const Color(0xFFF59E0B);
                            break;
                          case 'Super Admin':
                            roleColor = const Color(0xFFEC4899);
                            break;
                          case 'Front Desk':
                            roleColor = const Color(0xFF8B5CF6);
                            break;
                          case 'Anaesthetist':
                            roleColor = const Color(0xFF3B82F6);
                            break;
                          case 'Lab':
                            roleColor = const Color(0xFF0EA5E9);
                            break;
                          case 'Pharmacy':
                            roleColor = const Color(0xFF10B981);
                            break;
                          default:
                            roleColor = Colors.grey;
                            break;
                        }
                        return DataRow(
                          cells: [
                            DataCell(
                              Text(
                                '${(index + 1) + (_staffCurrentPage * _itemsPerPage)}',
                              ),
                            ),
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryColor.withOpacity(
                                    0.05,
                                  ),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  user.staffUniqueId ?? '\u2014',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryColor,
                                    fontSize: 13,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                              ),
                            ),
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: roleColor.withOpacity(0.1),
                                    child: Text(
                                      user.fullname.isNotEmpty
                                          ? user.fullname[0].toUpperCase()
                                          : '?',
                                      style: TextStyle(
                                        color: roleColor,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        user.fullname,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                      Text(
                                        user.email,
                                        style: const TextStyle(
                                          color: AppTheme.textSecondaryColor,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: roleColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  user.role,
                                  style: TextStyle(
                                    color: roleColor,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            if (_selectedRoleFilter == 'Doctor')
                              DataCell(
                                Text(
                                  user.specialization ?? '\u2014',
                                  style: const TextStyle(
                                    color: AppTheme.textSecondaryColor,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: user.status == 'active'
                                      ? Colors.green.withOpacity(0.1)
                                      : (user.status == 'suspended'
                                            ? Colors.red.withOpacity(0.1)
                                            : Colors.grey.withOpacity(0.1)),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: user.status == 'active'
                                            ? Colors.green
                                            : (user.status == 'suspended'
                                                  ? Colors.red
                                                  : Colors.grey),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      user.status[0].toUpperCase() +
                                          user.status.substring(1),
                                      style: TextStyle(
                                        color: user.status == 'active'
                                            ? Colors.green
                                            : (user.status == 'suspended'
                                                  ? Colors.red
                                                  : Colors.grey),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.visibility_outlined,
                                      size: 18,
                                      color: AppTheme.primaryColor,
                                    ),
                                    onPressed: () => context.go(
                                      AppRoutes.adminViewStaff,
                                      extra: user,
                                    ),
                                  ),
                                  if (user.role != 'Super Admin') ...[
                                    IconButton(
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                        color: AppTheme.primaryColor,
                                      ),
                                      onPressed: () =>
                                          _showEditDialog(context, user),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 18,
                                        color: Colors.redAccent,
                                      ),
                                      onPressed: () => _showDeleteConfirmation(
                                        context,
                                        user,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildStaffPaginationControls(int totalPages, bool isMobile) {
    if (totalPages <= 1) return const SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 24,
        vertical: isMobile ? 10 : 16,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              context.pageOfTotal(_staffCurrentPage + 1, totalPages),
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondaryColor,
                fontWeight: FontWeight.w500,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton(
                onPressed: _staffCurrentPage > 0
                    ? () => setState(() => _staffCurrentPage--)
                    : null,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(64, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  side: BorderSide(
                    color: _staffCurrentPage > 0
                        ? AppTheme.primaryColor
                        : AppTheme.borderColor,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.chevron_left, size: 16),
                    Text(context.tr('previous'), style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              OutlinedButton(
                onPressed: _staffCurrentPage < totalPages - 1
                    ? () => setState(() => _staffCurrentPage++)
                    : null,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(64, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  side: BorderSide(
                    color: _staffCurrentPage < totalPages - 1
                        ? AppTheme.primaryColor
                        : AppTheme.borderColor,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(context.tr('next'), style: const TextStyle(fontSize: 12)),
                    const Icon(Icons.chevron_right, size: 16),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStaffCards(List<UserModel> staff) {
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: staff.length,
      itemBuilder: (context, index) {
        final user = staff[index];
        Color roleColor;
        switch (user.role) {
          case 'Doctor':
            roleColor = const Color(0xFF6366F1);
            break;
          case 'Nurse':
            roleColor = const Color(0xFF14B8A6);
            break;
          case 'Admin':
            roleColor = const Color(0xFFF59E0B);
            break;
          case 'Super Admin':
            roleColor = const Color(0xFFEC4899);
            break;
          case 'Front Desk':
            roleColor = const Color(0xFF8B5CF6);
            break;
          case 'Anaesthetist':
            roleColor = const Color(0xFF3B82F6);
            break;
          case 'Lab':
            roleColor = const Color(0xFF0EA5E9);
            break;
          case 'Pharmacy':
            roleColor = const Color(0xFF10B981);
            break;
          default:
            roleColor = Colors.grey;
            break;
        }

        final statusColor = user.status == 'active'
            ? Colors.green
            : (user.status == 'suspended' ? Colors.red : Colors.grey);

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppTheme.borderColor.withOpacity(0.6),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: roleColor.withOpacity(0.1),
                    child: Text(
                      user.fullname.isNotEmpty
                          ? user.fullname[0].toUpperCase()
                          : '?',
                      style: TextStyle(
                        color: roleColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                user.fullname,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        Text(
                          user.email,
                          style: const TextStyle(
                            color: AppTheme.textSecondaryColor,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: roleColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      user.role,
                      style: TextStyle(
                        color: roleColor,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Staff ID',
                        style: TextStyle(
                          color: AppTheme.textSecondaryColor,
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        user.staffUniqueId ?? '\u2014',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        'Status',
                        style: TextStyle(
                          color: AppTheme.textSecondaryColor,
                          fontSize: 11,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: statusColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            user.status[0].toUpperCase() +
                                user.status.substring(1),
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(),
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    TextButton.icon(
                      onPressed: () =>
                          context.go(AppRoutes.adminViewStaff, extra: user),
                      icon: const Icon(Icons.visibility_outlined, size: 18),
                      label: const Text('View'),
                    ),
                    if (user.role != 'Super Admin') ...[
                      TextButton.icon(
                        onPressed: () => _showEditDialog(context, user),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit'),
                      ),
                      TextButton.icon(
                        onPressed: () => _showDeleteConfirmation(context, user),
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: Colors.redAccent,
                        ),
                        label: const Text(
                          'Delete',
                          style: TextStyle(color: Colors.redAccent),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSidebar(BuildContext context, {bool isMobile = false}) {
    final user = Provider.of<AuthProvider>(context).user;
    final isDark = AppTheme.isDark(context);

    return ValueListenableBuilder<bool>(
      valueListenable: SidebarState.isCollapsed,
      builder: (context, isSidebarCollapsed, _) {
        final effectiveCollapsed = isMobile ? false : isSidebarCollapsed;
        final width = isMobile ? double.infinity : (effectiveCollapsed ? 76.0 : 275.0);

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
                final showCollapsed = effectiveCollapsed || (!isMobile && sidebarBox.maxWidth < 210);

                return Column(
                  children: [
                    // Brand Header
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
                                  child: Align(
                                    alignment: isMobile
                                        ? Alignment.centerLeft
                                        : Alignment.center,
                                    child: Image.asset(
                                      'assets/image/full_logo.png',
                                      width: isMobile ? 96 : 110,
                                      height: isMobile ? 52 : 80,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),
                                if (isMobile)
                                  IconButton(
                                    onPressed: () =>
                                        Navigator.of(context).pop(),
                                    tooltip: 'Close Menu',
                                    icon: Icon(
                                      Icons.close_rounded,
                                      color: AppTheme.getTextSecondaryColor(
                                        context,
                                      ),
                                      size: 22,
                                    ),
                                    constraints: const BoxConstraints(
                                      minWidth: 36,
                                      minHeight: 36,
                                    ),
                                    padding: EdgeInsets.zero,
                                  )
                                else
                                  IconButton(
                                    onPressed: () =>
                                        SidebarState.setCollapsed(true),
                                    tooltip: 'Collapse Sidebar',
                                    icon: Icon(
                                      Icons.chevron_left_rounded,
                                      color: AppTheme.getTextSecondaryColor(
                                        context,
                                      ),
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

                    // Navigation Items (Categorized by AdminNavConfig)
                    Expanded(
                      child: ListView(
                        physics: const ClampingScrollPhysics(),
                        padding: EdgeInsets.symmetric(
                          horizontal: showCollapsed ? 4 : 0,
                          vertical: 10,
                        ),
                        children: [
                          ...() {
                            final sections =
                                AdminNavConfig.getCategorizedSections(user);
                            final List<Widget> widgets = [];
                            for (int i = 0; i < sections.length; i++) {
                              final section = sections[i];
                              if (showCollapsed) {
                                if (i > 0) {
                                  widgets.add(
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 4,
                                      ),
                                      child: Divider(
                                        height: 1,
                                        color: AppTheme.getBorderColor(context)
                                            .withValues(alpha: 0.6),
                                      ),
                                    ),
                                  );
                                }
                              } else {
                                widgets.add(
                                  Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      18,
                                      i == 0 ? 4 : 14,
                                      16,
                                      6,
                                    ),
                                    child: Text(
                                      section.title,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.8,
                                        color: AppTheme.getTextSecondaryColor(
                                          context,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }
                              for (final entry in section.entries) {
                                if (entry.isGroup) {
                                  widgets.add(
                                    _buildExpandableModuleGroup(
                                      entry,
                                      isMobile: isMobile,
                                      isCollapsed: showCollapsed,
                                    ),
                                  );
                                } else if (entry.index != null) {
                                  widgets.add(
                                    _buildSidebarItem(
                                      entry.index!,
                                      entry.icon,
                                      entry.label,
                                      isMobile: isMobile,
                                      isCollapsed: showCollapsed,
                                    ),
                                  );
                                }
                              }
                            }
                            return widgets;
                          }(),
                        ],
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
                            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                            icon: const Icon(
                              Icons.chevron_right_rounded,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        ),
                      ),

                    // User Profile Footer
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
                      child: user == null
                          ? const SizedBox.shrink()
                          : Consumer<AuthProvider>(
                              builder: (context, auth, _) {
                                final user = auth.user;
                                if (user == null) return const SizedBox.shrink();

                                if (showCollapsed) {
                                  return Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Tooltip(
                                        message: '${user.rawFullname ?? user.fullname} (${context.translateRole(user.role)})',
                                        preferBelow: false,
                                        child: InkWell(
                                          onTap: () => UserProfileDialog.show(context, user),
                                          borderRadius: BorderRadius.circular(18),
                                          child: CircleAvatar(
                                            backgroundColor: AppTheme.primaryColor,
                                            radius: 18,
                                            child: Text(
                                              (user.rawFullname ?? user.fullname).isNotEmpty
                                                  ? (user.rawFullname ?? user.fullname)[0].toUpperCase()
                                                  : '?',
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
                                          visualDensity: VisualDensity.compact,
                                          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                          padding: EdgeInsets.zero,
                                          onPressed: () => LogoutHelper.showLogoutConfirmation(
                                            context,
                                            auth,
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                }

                                return Row(
                                  children: [
                                    Expanded(
                                      child: InkWell(
                                        onTap: () =>
                                            UserProfileDialog.show(context, user),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Row(
                                          children: [
                                            CircleAvatar(
                                              backgroundColor: AppTheme.primaryColor,
                                              radius: 18,
                                              child: Text(
                                                (user.rawFullname ?? user.fullname)
                                                        .isNotEmpty
                                                    ? (user.rawFullname ??
                                                              user.fullname)[0]
                                                          .toUpperCase()
                                                    : '?',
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
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    user.rawFullname ?? user.fullname,
                                                    style: TextStyle(
                                                      fontWeight: FontWeight.w600,
                                                      fontSize: 13,
                                                      color: AppTheme.getTextPrimaryColor(context),
                                                    ),
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                  Text(
                                                    context.translateRole(user.role),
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

  Widget _buildExpandableModuleGroup(
    AdminNavEntry group, {
    bool isMobile = false,
    bool isCollapsed = false,
  }) {
    final String groupKey = group.groupKey!;
    final bool isExpanded = _expandedNavGroups.contains(groupKey);
    final bool isChildSelected = group.containsIndex(_selectedIndex) ||
        (_isRegisteringPatient && group.containsIndex(2));

    if (isCollapsed) {
      return Tooltip(
        message: group.label,
        preferBelow: false,
        child: InkWell(
          onTap: () {
            setState(() {
              SidebarState.setCollapsed(false);
              _expandedNavGroups.add(groupKey);
            });
          },
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: isChildSelected
                  ? AppTheme.primaryColor.withValues(alpha: 0.1)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Icon(
                group.icon,
                color: isChildSelected
                    ? AppTheme.primaryColor
                    : AppTheme.getTextSecondaryColor(context),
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
              if (isExpanded) {
                _expandedNavGroups.remove(groupKey);
              } else {
                _expandedNavGroups.add(groupKey);
              }
            });
          },
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: isChildSelected
                  ? AppTheme.primaryColor.withValues(alpha: 0.08)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  group.icon,
                  color: isChildSelected
                      ? AppTheme.primaryColor
                      : AppTheme.getTextSecondaryColor(context),
                  size: 20,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    group.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isChildSelected
                          ? AppTheme.primaryColor
                          : AppTheme.getTextPrimaryColor(context),
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
                Icon(
                  isExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: isChildSelected
                      ? AppTheme.primaryColor
                      : AppTheme.getTextSecondaryColor(context),
                  size: 18,
                ),
              ],
            ),
          ),
        ),
        if (isExpanded)
          Column(
            children: group.children
                .where((child) => child.index != null)
                .map(
                  (subItem) => _buildSidebarItem(
                    subItem.index!,
                    subItem.icon,
                    subItem.label,
                    isSubItem: true,
                    isMobile: isMobile,
                    isCollapsed: false,
                  ),
                )
                .toList(),
          ),
      ],
    );
  }

  void _navigateAdminByIndex(int index) {
    switch (index) {
      case 0:
        _safeGoRoute(AppRoutes.adminDashboard);
        break;
      case 1:
        _safeGoRoute(AppRoutes.adminUsers);
        break;
      case 2:
        _safeGoRoute(AppRoutes.adminPatients);
        break;
      case 3:
        _safeGoRoute(AppRoutes.adminSettings);
        break;
      case 4:
        _safeGoRoute(AppRoutes.adminAppointments);
        break;
      case 5:
        _safeGoRoute(AppRoutes.adminOpd);
        break;
      case 6:
        _safeGoRoute(AppRoutes.adminIpd);
        break;
      case 7:
        _safeGoRoute(AppRoutes.adminOt);
        break;
      case 8:
        _safeGoRoute(AppRoutes.adminShifts);
        break;
      case 9:
        _safeGoRoute(AppRoutes.adminIcu);
        break;
      case 10:
        _safeGoRoute(AppRoutes.adminBilling);
        break;
      case 11:
        _safeGoRoute(AppRoutes.adminInventory);
        break;
      case 12:
        _safeGoRoute(AppRoutes.adminHomeVisits);
        break;
      case 13:
        _safeGoRoute(AppRoutes.adminMedicationCatalog);
        break;
      case 14:
        _safeGoRoute(AppRoutes.adminHomeVisitConsumables);
        break;
      case 15:
        _safeGoRoute(AppRoutes.adminCarriedKitItems);
        break;
      case 16:
        _safeGoRoute(AppRoutes.adminIpdBeds);
        break;
      case 17:
        _safeGoRoute(AppRoutes.adminBillingServices);
        break;
      case 18:
        _safeGoRoute(AppRoutes.adminLabTestsMaster);
        break;
      case 19:
        _safeGoRoute(AppRoutes.adminSpecializations);
        break;
      case 20:
        _safeGoRoute(AppRoutes.adminDbInitialization);
        break;
      case 21:
        _safeGoRoute(AppRoutes.adminDepartments);
        break;
      case 22:
        _safeGoRoute(AppRoutes.adminOperationTheatres);
        break;
      case 23:
        _safeGoRoute(AppRoutes.adminNurseShifts);
        break;
      case 24:
        _safeGoRoute(AppRoutes.adminRegionalAddress);
        break;
      default:
        _safeGoRoute(AppRoutes.adminDashboard);
        break;
    }
  }

  String _translateAdminLabel(BuildContext context, String label, {bool isSubItem = false}) {
    if (isSubItem) {
      // Master Catalog items stay strictly in English
      return label;
    }
    final lower = label.trim().toLowerCase();
    if (lower.contains('billing') || lower.contains('invoice')) {
      return label; // Billing & Invoices must ALWAYS stay strictly English
    }
    if (lower == 'home visit care' || lower.contains('home visit')) {
      final isTamil = Provider.of<LanguageProvider>(context).isTamil;
      return isTamil ? 'வீட்டுப் பராமரிப்பு சேவை' : label;
    }
    return label;
  }

  Widget _buildSidebarItem(
    int index,
    IconData icon,
    String label, {
    bool isSubItem = false,
    bool isMobile = false,
    bool isCollapsed = false,
  }) {
    final bool inPatientOverlay =
        (_isRegisteringPatient || _viewPatient != null) && index == 2;
    final bool inStaffOverlay = _viewingStaffProfile != null && index == 1;
    final bool inHomeVisitOverlay = _selectedHomeVisitId != null && index == 12;
    bool isSelected =
        (_selectedIndex == index &&
            !_isRegisteringPatient &&
            _viewingStaffProfile == null) ||
        inPatientOverlay ||
        inStaffOverlay ||
        inHomeVisitOverlay;
    final displayLabel = _translateAdminLabel(context, label, isSubItem: isSubItem);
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
        onTap: () async {
          if (isMobile) {
            Navigator.of(context).pop();
          }
          if (UnsavedChangesHelper.hasUnsavedChanges) {
            final shouldLeave = await _confirmLeaveRegistration();
            if (!shouldLeave || !mounted) return;
            UnsavedChangesHelper.clear();
            setState(() {
              _isRegisteringPatient = false;
              _patientToComplete = null;
            });
          } else if (_isRegisteringPatient) {
            setState(() {
              _isRegisteringPatient = false;
              _patientToComplete = null;
            });
          }
          if (!mounted) return;
          _navigateAdminByIndex(index);
        },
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
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      displayLabel,
                      style: TextStyle(
                        color: isSelected ? Colors.white : AppTheme.getTextPrimaryColor(context),
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : (isSubItem ? FontWeight.w600 : FontWeight.bold),
                        fontSize: isSubItem ? 13 : 14,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
      ),
    ),
  );
}

  Widget _buildBannerTopBar(BuildContext context, bool isMobile) {
    final isDark = AppTheme.isDark(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (isMobile) ...[
          Builder(
            builder: (context) => IconButton(
              icon: Icon(Icons.menu, color: AppTheme.getTextPrimaryColor(context)),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          ),
          const SizedBox(width: 6),
        ],

        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isMobile ? double.infinity : 520,
              ),
              child: InkWell(
                onTap: _showSearchOverlay,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  height: 40,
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
                              color: Colors.black.withValues(alpha: 0.04),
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
                      Expanded(
                        child: Text(
                          context.tr(
                            'search_anything',
                            fallback: isMobile
                                ? 'Search modules, beds...'
                                : 'Search modules, IPD beds, staff, patients (e.g. IPD Beds, Rice, Doctor)...',
                          ),
                          style: TextStyle(
                            fontSize: 13.5,
                            color: AppTheme.getTextSecondaryColor(context),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),

        if (!isMobile) ...[
          const SizedBox(width: 16),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Notification icon button with badge
              Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    icon: Icon(
                      _adminNotifications.any((n) => n['is_read'] == false)
                          ? Icons.notifications_active_outlined
                          : Icons.notifications_none_outlined,
                      color: _adminNotifications.any((n) => n['is_read'] == false)
                          ? AppTheme.dangerColor
                          : AppTheme.getTextPrimaryColor(context),
                      size: 22,
                    ),
                    tooltip: context.tr('notifications', fallback: 'Notifications'),
                    onPressed: _showAdminNotificationsDialog,
                  ),
                  if (_adminNotifications.any((n) => n['is_read'] == false))
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: AppTheme.dangerColor,
                          shape: BoxShape.circle,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        child: Text(
                          '${_adminNotifications.where((n) => n['is_read'] == false).length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 6),
              // Help / Question Mark icon button
              IconButton(
                icon: Icon(
                  Icons.help_outline,
                  color: AppTheme.getTextPrimaryColor(context),
                  size: 22,
                ),
                tooltip: context.tr('help', fallback: 'Help & Operational Guide'),
                onPressed: _showAdminHelpDialog,
              ),
              const SizedBox(width: 10),
              // Share button with share icon
              ElevatedButton.icon(
                onPressed: _showAdminShareDialog,
                icon: const Icon(Icons.share_outlined, size: 16),
                label: Text(
                  context.tr('share', fallback: 'Share'),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(86, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  elevation: 0,
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          const AdminLiveClock(),
          const SizedBox(width: 10),
          const AppTopBarActions(
            showClock: false,
            showLanguageToggle: false,
          ),
          const SizedBox(width: 10),
          _buildHeaderProfileMenu(context, false),
        ],
        if (isMobile) ...[
          const SizedBox(width: 6),
          IconButton(
            icon: Icon(
              _adminNotifications.any((n) => n['is_read'] == false)
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_none_outlined,
              color: _adminNotifications.any((n) => n['is_read'] == false)
                  ? AppTheme.dangerColor
                  : AppTheme.getTextPrimaryColor(context),
              size: 20,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            tooltip: 'Notifications',
            onPressed: _showAdminNotificationsDialog,
          ),
          const SizedBox(width: 2),
          PopupMenuButton<String>(
            icon: Icon(
              Icons.more_vert,
              color: AppTheme.getTextPrimaryColor(context),
              size: 20,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            tooltip: 'More Actions',
            onSelected: (val) {
              if (val == 'help') _showAdminHelpDialog();
              if (val == 'share') _showAdminShareDialog();
            },
            itemBuilder: (ctx) => const [
              PopupMenuItem(
                value: 'help',
                child: Row(
                  children: [
                    Icon(Icons.help_outline, size: 18),
                    SizedBox(width: 10),
                    Text('Help & Operational Guide'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'share',
                child: Row(
                  children: [
                    Icon(Icons.share_outlined, size: 18),
                    SizedBox(width: 10),
                    Text('Share SPMC'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
          const AppTopBarActions(
            showClock: false,
            showLanguageToggle: false,
          ),
          const SizedBox(width: 8),
          _buildHeaderProfileMenu(context, true),
        ],
      ],
    );
  }

  Widget _buildHeaderProfileMenu(BuildContext context, bool isMobile) {
    final isDark = AppTheme.isDark(context);
    final double width = MediaQuery.of(context).size.width;
    final bool showNameLabel = !isMobile && width >= 1120;

    return Consumer<AuthProvider>(
      builder: (context, auth, _) {
        final user = auth.user;
        if (user == null) return const SizedBox.shrink();

        final displayName = (user.rawFullname != null &&
                user.rawFullname!.trim().isNotEmpty)
            ? user.rawFullname!.trim()
            : (user.fullname.trim().isNotEmpty ? user.fullname.trim() : 'Admin');
        final String initial = displayName[0].toUpperCase();
        final String roleLabel = context.translateRole(user.role);

        return PopupMenuButton<String>(
          key: const Key('admin_header_profile_menu'),
          tooltip: '$displayName ($roleLabel)',
          offset: const Offset(0, 44),
          color: AppTheme.getCardColor(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: AppTheme.getBorderColor(context)),
          ),
          onSelected: (value) {
            if (value == 'profile') {
              UserProfileDialog.show(context, user);
            } else if (value == 'settings') {
              AppSettingsDialog.show(context);
            } else if (value == 'logout') {
              LogoutHelper.showLogoutConfirmation(context, auth);
            }
          },
          itemBuilder: (menuCtx) => [
            PopupMenuItem<String>(
              enabled: false,
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: AppTheme.primaryColor,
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
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: AppTheme.getTextPrimaryColor(context),
                          ),
                        ),
                        Text(
                          roleLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.getTextSecondaryColor(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const PopupMenuDivider(),
            PopupMenuItem<String>(
              value: 'profile',
              child: Row(
                children: [
                  Icon(
                    Icons.person_outline_rounded,
                    size: 18,
                    color: AppTheme.getTextPrimaryColor(context),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    context.tr('profile', fallback: 'View Profile'),
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.getTextPrimaryColor(context),
                    ),
                  ),
                ],
              ),
            ),
            PopupMenuItem<String>(
              value: 'settings',
              child: Row(
                children: [
                  Icon(
                    Icons.settings_outlined,
                    size: 18,
                    color: AppTheme.getTextPrimaryColor(context),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    context.tr('settings', fallback: 'Settings'),
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.getTextPrimaryColor(context),
                    ),
                  ),
                ],
              ),
            ),
            const PopupMenuDivider(),
            PopupMenuItem<String>(
              value: 'logout',
              child: Row(
                children: [
                  const Icon(
                    Icons.logout_rounded,
                    size: 18,
                    color: AppTheme.dangerColor,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    context.tr('logout', fallback: 'Logout'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.dangerColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
          child: Container(
            height: isMobile ? 34 : 38,
            padding: isMobile
                ? const EdgeInsets.all(2)
                : const EdgeInsets.fromLTRB(4, 3, 8, 3),
            decoration: BoxDecoration(
              color: isDark ? AppTheme.darkCardColor : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: isDark
                    ? AppTheme.darkBorderColor
                    : const Color(0xFFCBD5E1),
                width: 1.2,
              ),
              boxShadow: isDark
                  ? []
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: isMobile ? 14 : 15,
                  backgroundColor: AppTheme.primaryColor,
                  child: Text(
                    initial,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
                if (showNameLabel) ...[
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 120),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            height: 1.1,
                            color: AppTheme.getTextPrimaryColor(context),
                          ),
                        ),
                        Text(
                          roleLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            height: 1.1,
                            color: AppTheme.getTextSecondaryColor(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (!isMobile) ...[
                  const SizedBox(width: 4),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: AppTheme.getTextSecondaryColor(context),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, bool isMobile) {
    return Container(
      decoration: const BoxDecoration(color: Colors.transparent),
      padding: EdgeInsets.only(
        left: isMobile ? 16 : 24,
        right: isMobile ? 16 : 24,
        top: 20,
        bottom: 0,
      ),
      child: _buildBannerTopBar(context, isMobile),
    );
  }

  // ─── Header Dialogs: Notifications, Help, Share ─────────────────────────────

  Future<void> _fetchAdminNotifications() async {
    if (_isLoadingNotifications) return;
    _isLoadingNotifications = true;
    try {
      final list = await NotificationController().fetchNotifications();
      if (mounted) {
        setState(() {
          _adminNotifications = list;
          _isLoadingNotifications = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingNotifications = false;
        });
      }
    }
  }

  void _showAdminNotificationsDialog() {
    _fetchAdminNotifications();
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (modalCtx, setDialogState) {
            final unread = _adminNotifications.where((n) => n['is_read'] == false).toList();
            final read = _adminNotifications.where((n) => n['is_read'] == true).toList();

            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Container(
                width: 520,
                height: 520,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.notifications_active_outlined, color: AppTheme.primaryColor, size: 22),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Notifications & Alerts',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Hospital updates, catalog alerts & system logs',
                                style: TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                              ),
                            ],
                          ),
                        ),
                        if (unread.isNotEmpty)
                          TextButton(
                            onPressed: () async {
                              for (final n in unread) {
                                final id = n['id'];
                                if (id is int) {
                                  await NotificationController().markAsRead(id);
                                }
                              }
                              await _fetchAdminNotifications();
                              setDialogState(() {});
                              setState(() {});
                            },
                            child: const Text('Mark all as read', style: TextStyle(fontSize: 12, color: AppTheme.primaryColor, fontWeight: FontWeight.bold)),
                          ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 20),
                          onPressed: () => Navigator.of(dialogCtx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Divider(height: 1),
                    const SizedBox(height: 10),

                    // Notification list / Empty state
                    Expanded(
                      child: _adminNotifications.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.notifications_off_outlined, size: 54, color: Colors.grey.shade400),
                                  const SizedBox(height: 14),
                                  const Text(
                                    'No Notifications Right Now',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppTheme.textPrimaryColor),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'You\'re all caught up! New operational updates,\nbed alerts, and system notices will appear here.',
                                    style: TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            )
                          : ListView(
                              children: [
                                if (unread.isNotEmpty) ...[
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 6.0),
                                    child: Row(
                                      children: [
                                        const Text('NEW ALERTS', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: AppTheme.dangerColor)),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                          decoration: BoxDecoration(color: AppTheme.dangerBg, borderRadius: BorderRadius.circular(10)),
                                          child: Text('${unread.length}', style: const TextStyle(color: AppTheme.dangerColor, fontSize: 10, fontWeight: FontWeight.bold)),
                                        ),
                                      ],
                                    ),
                                  ),
                                  ...unread.map((n) => _buildAdminNotificationTile(n, setDialogState)),
                                ],
                                if (read.isNotEmpty) ...[
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 6.0),
                                    child: Text('EARLIER', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: AppTheme.textSecondaryColor)),
                                  ),
                                  ...read.map((n) => _buildAdminNotificationTile(n, setDialogState)),
                                ],
                              ],
                            ),
                    ),

                    const Divider(height: 1),
                    const SizedBox(height: 10),

                    // Bottom Bar
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton.icon(
                          onPressed: () async {
                            await _fetchAdminNotifications();
                            setDialogState(() {});
                            setState(() {});
                          },
                          icon: const Icon(Icons.refresh, size: 16),
                          label: const Text('Refresh', style: TextStyle(fontSize: 12)),
                        ),
                        OutlinedButton(
                          onPressed: () => Navigator.of(dialogCtx).pop(),
                          style: AppTheme.cancelButton,
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildAdminNotificationTile(Map<String, dynamic> n, StateSetter setDialogState) {
    final bool isUnread = n['is_read'] == false;
    final title = n['title']?.toString() ?? 'Hospital Notification';
    final message = n['message']?.toString() ?? '';
    final createdAt = n['created_at']?.toString();
    String formattedDate = '-';
    if (createdAt != null && createdAt.isNotEmpty) {
      try {
        final dt = DateTime.parse(createdAt).toLocal();
        formattedDate = DateFormat('dd MMM yyyy, hh:mm a').format(dt);
      } catch (_) {
        formattedDate = createdAt;
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isUnread ? AppTheme.primaryColor.withValues(alpha: 0.05) : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isUnread ? AppTheme.primaryColor.withValues(alpha: 0.25) : Colors.grey.shade200,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isUnread ? AppTheme.dangerBg : Colors.grey.shade200,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isUnread ? Icons.notifications_active : Icons.notifications_none,
              color: isUnread ? AppTheme.dangerColor : AppTheme.textSecondaryColor,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: isUnread ? FontWeight.bold : FontWeight.w600,
                    fontSize: 13,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  message,
                  style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                ),
                const SizedBox(height: 5),
                Text(
                  formattedDate,
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
                ),
              ],
            ),
          ),
          if (isUnread) ...[
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.check_circle_outline, size: 18, color: AppTheme.primaryColor),
              tooltip: 'Mark as read',
              onPressed: () async {
                final id = n['id'];
                if (id is int) {
                  await NotificationController().markAsRead(id);
                  await _fetchAdminNotifications();
                  setDialogState(() {});
                  setState(() {});
                }
              },
            ),
          ],
        ],
      ),
    );
  }

  void _showAdminHelpDialog() {
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Container(
            width: 600,
            constraints: const BoxConstraints(maxHeight: 620),
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.help_outline, color: AppTheme.primaryColor, size: 24),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Admin Help & Operational Guide',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Guidance for IPD Beds, Master Catalog & Hospital Admin Operations',
                            style: TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => Navigator.of(dialogCtx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 16),

                // Content
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHelpSection(
                          icon: Icons.hotel_outlined,
                          title: 'IPD Beds Master Catalog',
                          content: '• Adding Beds: Click "+ Add Bed". Bed numbers must be alphanumeric with at least one number (e.g. G-101, SP-205, ICU-301). Exclusively alphabetic inputs are rejected.\n'
                              '• Ward Categories: Select from General, ICU, Semi-Private, Deluxe, etc. Ward category is mandatory and defaults to unselected placeholder.\n'
                              '• Initial Status: Choose Available, Reserved, Under Maintenance, or Cleaning.\n'
                              '• Occupancy Rule: Beds currently occupied by admitted patients cannot be marked Available until the patient is formally discharged.',
                        ),
                        const SizedBox(height: 14),
                        _buildHelpSection(
                          icon: Icons.restaurant_outlined,
                          title: 'Food Stock & Inventory Management',
                          content: '• Stock Quantities: Enter valid numerical values up to 1,000,000. Rejects zero for initial quantities.\n'
                              '• Expiry Dates: Approaching expiration items (< 30 days) appear under Expiring Soon Alerts with days-remaining countdowns.\n'
                              '• Search & Filters: Use the search box above the catalog list to find groceries, consumables, or drugs by keyword.\n'
                              '• Replenishments: Trigger automatic purchase replenishment requests when items hit low-stock thresholds.',
                        ),
                        const SizedBox(height: 14),
                        _buildHelpSection(
                          icon: Icons.medication_outlined,
                          title: 'Medicine Catalog & Pharmacy Master',
                          content: '• Adding Medicines: Click "+ Add Medication". Specify drug name, category (Medicine, ICU Consumable, Surgical Item), and default dispensing unit (tabs, caps, vials, etc.).\n'
                              '• Stock & Alert Levels: Set initial physical stock and low-stock threshold triggers.\n'
                              '• Quick Search: Search medications by brand or generic name (e.g. Paracetamol) instantly across the table or using the top header search bar.',
                        ),
                        const SizedBox(height: 14),
                        _buildHelpSection(
                          icon: Icons.admin_panel_settings_outlined,
                          title: 'Role-Based Access Control (RBAC) & Staff',
                          content: '• Staff Management: Register doctors, nurses, pharmacists, and front desk operators.\n'
                              '• Department Permissions: Assign specific access rules and view patient medical histories securely.\n'
                              '• Password Security: Passwords must conform to SPMC Hospital Security Policy (minimum 8 characters with numbers & symbols).',
                        ),
                        const SizedBox(height: 14),
                        _buildHelpSection(
                          icon: Icons.support_agent_outlined,
                          title: 'Hospital IT Helpdesk & Support',
                          content: '• Support Email: support@sriponnimedicalcentre.com\n'
                              '• Helpdesk Hotline: +91 431 2345678 (Ext: 1001)\n'
                              '• Emergency HIS Support: 24/7 Operations Command Desk\n'
                              '• Location: Sri Ponni Medical Centre, Main Block Ground Floor.',
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 12),

                // Footer
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ElevatedButton(
                      onPressed: () => Navigator.of(dialogCtx).pop(),
                      style: AppTheme.primaryButton,
                      child: const Text('Got It'),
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

  Widget _buildHelpSection({
    required IconData icon,
    required String title,
    required String content,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppTheme.primaryColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppTheme.textPrimaryColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            content,
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor, height: 1.45),
          ),
        ],
      ),
    );
  }

  String _getCurrentPageTitle() {
    switch (_selectedIndex) {
      case 0:
        return 'Admin Control Panel';
      case 1:
        return 'Staff Management';
      case 2:
        return 'Patients Registry';
      case 3:
        return 'Access Control (RBAC)';
      case 4:
        return 'Appointments Management';
      case 5:
        return 'OPD Management';
      case 6:
        return 'IPD Management';
      case 7:
        return 'OT Management';
      case 8:
        return 'Shift Allocation';
      case 11:
        return 'Master Catalog / Food Stock Management';
      case 13:
        return 'Master Catalog / Medicine Catalog';
      case 14:
        return 'Master Catalog / Home Visit Consumables';
      case 15:
        return 'Master Catalog / Carried Kit Items';
      case 16:
        return 'Master Catalog / IPD Beds';
      case 17:
        return 'Master Catalog / Billing & Services';
      case 18:
        return 'Master Catalog / Lab Tests Catalog';
      case 19:
        return 'Master Catalog / Specializations Master';
      case 20:
        return 'Master Catalog / Database Initialization';
      case 21:
        return 'Master Catalog / Department Master';
      case 22:
        return 'Master Catalog / Operation Theatres Master';
      case 23:
        return 'Master Catalog / Nurse Shift Master';
      case 24:
        return 'Master Catalog / Regional Address Master';
      default:
        return 'Admin Dashboard';
    }
  }

  void _showAdminShareDialog() {
    final pageTitle = _getCurrentPageTitle();
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    final userName = (user?.rawFullname?.isNotEmpty == true
            ? user!.rawFullname!
            : (user?.fullname.isNotEmpty == true ? user!.fullname : user?.role)) ??
        'Admin';
    final nowFormatted = DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now());
    final currentUrl = Uri.base.toString();

    final summaryText = 'Sri Ponni Medical Centre - Hospital Management System\n'
        'Page: $pageTitle\n'
        'Generated By: $userName\n'
        'Timestamp: $nowFormatted\n'
        'URL: $currentUrl';

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (modalCtx, setShareState) {
            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Container(
                width: 500,
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.share_outlined, color: AppTheme.primaryColor, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Share Page & Information',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Current View: $pageTitle',
                                style: const TextStyle(fontSize: 12, color: AppTheme.primaryColor, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 20),
                          onPressed: () => Navigator.of(dialogCtx).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Divider(height: 1),
                    const SizedBox(height: 18),

                    // Direct Page Link Box
                    const Text('Page Direct Link', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textPrimaryColor)),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.borderColor),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.link, size: 18, color: AppTheme.textSecondaryColor),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              currentUrl,
                              style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryColor,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              minimumSize: const Size(80, 36),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(text: currentUrl));
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Page link copied to clipboard!'),
                                    backgroundColor: AppTheme.primaryColor,
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.copy, size: 14),
                            label: const Text('Copy Link', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Share Options Row
                    const Text('Quick Share Actions', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.textPrimaryColor)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        // Copy Summary Button
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              side: const BorderSide(color: AppTheme.primaryColor),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(text: summaryText));
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Page summary copied to clipboard!'),
                                    backgroundColor: AppTheme.secondaryColor,
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.description_outlined, size: 16, color: AppTheme.primaryColor),
                            label: const Text('Copy Summary', style: TextStyle(color: AppTheme.primaryColor, fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Email Share Button
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              side: const BorderSide(color: Color(0xFF0284C7)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () async {
                              final emailUri = Uri(
                                scheme: 'mailto',
                                queryParameters: {
                                  'subject': 'SPMC HMS - $pageTitle',
                                  'body': 'Hi,\n\nPlease find the details for $pageTitle on Sri Ponni Medical Centre HMS:\n\n$summaryText\n\nRegards,\n$userName',
                                },
                              );
                              try {
                                if (await canLaunchUrl(emailUri)) {
                                  await launchUrl(emailUri);
                                } else {
                                  await Clipboard.setData(ClipboardData(text: summaryText));
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Email client not found. Summary copied to clipboard!'),
                                        backgroundColor: AppTheme.primaryColor,
                                      ),
                                    );
                                  }
                                }
                              } catch (_) {
                                await Clipboard.setData(ClipboardData(text: summaryText));
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Summary copied to clipboard!'),
                                      backgroundColor: AppTheme.primaryColor,
                                    ),
                                  );
                                }
                              }
                            },
                            icon: const Icon(Icons.email_outlined, size: 16, color: Color(0xFF0284C7)),
                            label: const Text('Email Details', style: TextStyle(color: Color(0xFF0284C7), fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),
                    const Divider(height: 1),
                    const SizedBox(height: 12),

                    // Close Button
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: () => Navigator.of(dialogCtx).pop(),
                          style: AppTheme.cancelButton,
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildGreeting() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Welcome back,',
          style: TextStyle(
            fontSize: 14,
            color: AppTheme.textSecondaryColor,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Row(
          children: const [
            Flexible(
              child: Text(
                'System Admin',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimaryColor,
                ),
              ),
            ),
            SizedBox(width: 8),
            Text('👋', style: TextStyle(fontSize: 24)),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Here\'s what\'s happening in your hospital today.',
          style: TextStyle(
            color: AppTheme.textSecondaryColor,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildStatsRow(bool isMobile) {
    final card1 = _buildStatCard(
      'Total Staff',
      _totalStaffCount,
      _totalStaffCount == '--' ? '' : 'Registered',
      Icons.people_alt_outlined,
      AppTheme.primaryColor,
      isMobile,
      () => context.go(AppRoutes.adminUsers),
    );

    final card2 = _buildStatCard(
      'Total Patients',
      _totalPatientsCount,
      _totalPatientsCount == '--' ? '' : 'Registered',
      Icons.personal_injury_outlined,
      AppTheme.secondaryColor,
      isMobile,
      () => context.go(AppRoutes.adminPatients),
    );

    final card3 = _buildStatCard(
      'Today\'s Appointments',
      _todayAppointmentsCount,
      _todayAppointmentsCount == '--' ? '' : 'Scheduled',
      Icons.calendar_today_outlined,
      AppTheme.nurseColor,
      isMobile,
      () => context.go(AppRoutes.adminAppointments),
    );

    final card4 = _buildStatCard(
      'Active Home Visits',
      _activeHomeVisitsCount,
      _activeHomeVisitsCount == '--' ? '' : 'Active / Scheduled',
      Icons.home_work_outlined,
      AppTheme.warningColor,
      isMobile,
      () => context.go(AppRoutes.adminHomeVisits),
    );

    if (isMobile) {
      return LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth <= 12) return const SizedBox.shrink();
          final cardWidth = math.max(0.0, (constraints.maxWidth - 12) / 2);
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(width: cardWidth, child: card1),
              SizedBox(width: cardWidth, child: card2),
              SizedBox(width: cardWidth, child: card3),
              SizedBox(width: cardWidth, child: card4),
            ],
          );
        },
      );
    }

    return Row(
      children: [
        Expanded(child: card1),
        const SizedBox(width: 16),
        Expanded(child: card2),
        const SizedBox(width: 16),
        Expanded(child: card3),
        const SizedBox(width: 16),
        Expanded(child: card4),
      ],
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    String sub,
    IconData icon,
    Color color,
    bool isMobile,
    VoidCallback onViewDetails,
  ) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor.withValues(alpha: 0.5)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(isMobile ? 7 : 10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: isMobile ? 18 : 22),
              ),
              SizedBox(width: isMobile ? 8 : 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: TextStyle(
                        fontSize: isMobile ? 20 : 26,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryColor,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      title,
                      style: TextStyle(
                        color: AppTheme.textSecondaryColor,
                        fontSize: isMobile ? 10.5 : 11,
                        fontWeight: FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: isMobile ? 8 : 16),
          InkWell(
            onTap: onViewDetails,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    context.tr('view_details', fallback: 'View details'),
                    style: TextStyle(
                      color: AppTheme.primaryColor,
                      fontSize: isMobile ? 11 : 12,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.arrow_forward,
                  color: AppTheme.primaryColor,
                  size: isMobile ? 12 : 14,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlertsSection([bool isMobile = false]) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.logoRed.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.report_problem_outlined,
                        color: AppTheme.logoRed,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        context.tr('system_alerts', fallback: 'System Alerts'),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () {},
                child: Text(
                  context.tr('view_all_alerts', fallback: 'View all alerts'),
                  style: const TextStyle(
                    color: AppTheme.logoRed,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildAlertItem(
            Colors.orange.shade50,
            Colors.orange.shade900,
            'Database backup planned for tonight at 02:00 AM',
            'System',
          ),
        ],
      ),
    );
  }

  Widget _buildAlertItem(Color bg, Color textColor, String text, String type) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: textColor.withOpacity(0.1), width: 1),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                type,
                style: TextStyle(
                  color: textColor.withOpacity(0.7),
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.more_vert,
                color: textColor.withOpacity(0.7),
                size: 18,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions([bool isMobile = false]) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('admin_actions', fallback: 'Administrative Actions'),
                style: const TextStyle(
                  color: AppTheme.textPrimaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: 32,
                height: 3,
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (isMobile)
            Column(
              children: [
                Row(
                  children: [
                    _buildActionGridItem(
                      Icons.person_add_outlined,
                      context.tr('register_new_staff', fallback: 'Register\nNew Staff'),
                      () => _showAddUserDialog(context),
                    ),
                    const SizedBox(width: 12),
                    _buildActionGridItem(
                      Icons.person_add_alt_1_outlined,
                      context.tr('register_new_patient', fallback: 'Register\nNew Patient'),
                      () => context.go(AppRoutes.adminNewPatient),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _buildActionGridItem(
                      Icons.receipt_long_outlined,
                      'Billing &\nInvoices',
                      () => context.go(AppRoutes.adminBilling),
                    ),
                    const SizedBox(width: 12),
                    _buildActionGridItem(
                      Icons.inventory_2_outlined,
                      context.tr('inventory', fallback: 'Inventory\nManagement'),
                      () => context.go(AppRoutes.adminInventory),
                    ),
                  ],
                ),
              ],
            )
          else
            Row(
              children: [
                _buildActionGridItem(
                  Icons.person_add_outlined,
                  context.tr('register_new_staff', fallback: 'Register\nNew Staff'),
                  () => _showAddUserDialog(context),
                ),
                const SizedBox(width: 12),
                _buildActionGridItem(
                  Icons.person_add_alt_1_outlined,
                  context.tr('register_new_patient', fallback: 'Register\nNew Patient'),
                  () => context.go(AppRoutes.adminNewPatient),
                ),
                const SizedBox(width: 12),
                _buildActionGridItem(
                  Icons.receipt_long_outlined,
                  'Billing &\nInvoices',
                  () => context.go(AppRoutes.adminBilling),
                ),
                const SizedBox(width: 12),
                _buildActionGridItem(
                  Icons.inventory_2_outlined,
                  context.tr('inventory', fallback: 'Inventory\nManagement'),
                  () => context.go(AppRoutes.adminInventory),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildActionGridItem(IconData icon, String label, VoidCallback onTap) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.borderColor.withOpacity(0.7)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withOpacity(0.06),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppTheme.primaryColor, size: 20),
              ),
              const SizedBox(height: 10),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimaryColor,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  Widget _buildStaffOverviewChart([bool isMobile = false]) {
    final List<double> weeklyData = _getFilteredWeeklyStaffData();
    const List<String> weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const Map<String, String> fullDayNames = {
      'Mon': 'Monday',
      'Tue': 'Tuesday',
      'Wed': 'Wednesday',
      'Thu': 'Thursday',
      'Fri': 'Friday',
      'Sat': 'Saturday',
      'Sun': 'Sunday',
    };

    final int todayIndex = (DateTime.now().weekday - 1).clamp(0, 6);
    final double maxVal = weeklyData.isNotEmpty ? weeklyData.reduce(math.max) : 20.0;
    final double maxY = maxVal <= 5.0
        ? 5.0
        : (maxVal <= 10.0
            ? 10.0
            : (maxVal <= 20.0 ? 20.0 : ((maxVal / 10.0).ceil() * 10.0)));
    final double step = maxY / 4.0;
    final List<String> yLabels = [
      maxY.toInt().toString(),
      (step * 3).toInt().toString(),
      (step * 2).toInt().toString(),
      step.toInt().toString(),
      '0',
    ];

    final int selectedDayIndex = _selectedStaffOverviewDayIndex.clamp(0, 6);
    final String selectedDayAbbr = weekdays[selectedDayIndex];
    final String selectedDayFull = fullDayNames[selectedDayAbbr] ?? selectedDayAbbr;
    final bool isSelectedToday = selectedDayIndex == todayIndex;
    final int todayOnDutyCount = weeklyData.length > todayIndex ? weeklyData[todayIndex].toInt() : 0;
    final breakdown = _getDayStaffBreakdown(selectedDayIndex);

    final Widget headerIconBadge = Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(
        Icons.groups_outlined,
        color: AppTheme.primaryColor,
        size: 22,
      ),
    );

    final Widget headerTitleColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('staff_roster', fallback: 'Staff On-Duty Roster'),
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 17,
            color: AppTheme.textPrimaryColor,
          ),
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 3),
        Text(
          context.tr('staff_roster_sub', fallback: 'Daily scheduled hospital duty presence (Mon – Sun)'),
          style: const TextStyle(
            fontSize: 12,
            color: AppTheme.textSecondaryColor,
            fontWeight: FontWeight.w500,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );

    Widget buildTodayStatusPill(double maxWidth) => ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.secondaryColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: AppTheme.secondaryColor.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                color: AppTheme.secondaryColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                context.tr(
                  'today_on_duty',
                  fallback: 'Today: $todayOnDutyCount On Duty',
                  params: {'count': '$todayOnDutyCount'},
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.secondaryColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final Widget roleFilterMenu = PopupMenuButton<String>(
      tooltip: 'Filter staff role',
      initialValue: _selectedStaffOverviewFilter,
      onSelected: (String val) {
        setState(() {
          _selectedStaffOverviewFilter = val;
        });
      },
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppTheme.borderColor),
      ),
      color: Colors.white,
      elevation: 4,
      itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
        const PopupMenuItem<String>(
          value: 'This Week',
          child: Row(
            children: [
              Icon(
                Icons.calendar_today_outlined,
                size: 16,
                color: AppTheme.primaryColor,
              ),
              SizedBox(width: 8),
              Text(
                'All Staff',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const PopupMenuItem<String>(
          value: 'Doctors',
          child: Row(
            children: [
              Icon(
                Icons.medical_services_outlined,
                size: 16,
                color: AppTheme.primaryColor,
              ),
              SizedBox(width: 8),
              Text(
                'Doctors Only',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const PopupMenuItem<String>(
          value: 'Nurses',
          child: Row(
            children: [
              Icon(
                Icons.health_and_safety_outlined,
                size: 16,
                color: AppTheme.secondaryColor,
              ),
              SizedBox(width: 8),
              Text(
                'Nurses Only',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const PopupMenuItem<String>(
          value: 'Admin & Support',
          child: Row(
            children: [
              Icon(
                Icons.admin_panel_settings_outlined,
                size: 16,
                color: AppTheme.warningColor,
              ),
              SizedBox(width: 8),
              Text(
                'Admin & Support',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _selectedStaffOverviewFilter == 'This Week'
                  ? 'All Roles'
                  : _selectedStaffOverviewFilter,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimaryColor,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.keyboard_arrow_down,
              size: 15,
              color: AppTheme.textSecondaryColor,
            ),
          ],
        ),
      ),
    );

    return Container(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row (stacks controls cleanly on mobile / narrow panes)
          LayoutBuilder(
            builder: (context, constraints) {
              final Widget todayPill = buildTodayStatusPill(constraints.maxWidth);
              if (isMobile || constraints.maxWidth < 440) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        headerIconBadge,
                        const SizedBox(width: 12),
                        Expanded(child: headerTitleColumn),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [todayPill, roleFilterMenu],
                    ),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  headerIconBadge,
                  const SizedBox(width: 12),
                  Expanded(child: headerTitleColumn),
                  const SizedBox(width: 8),
                  todayPill,
                  const SizedBox(width: 8),
                  roleFilterMenu,
                ],
              );
            },
          ),

          const SizedBox(height: 14),

          // Visual Legend / Helper Strip
          Wrap(
            spacing: 16,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 12,
                    height: 3,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'On-Duty Count (Scheduled)',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondaryColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: AppTheme.secondaryColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'Today Indicator',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondaryColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'Tap any day below for details',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Line Graph
          SizedBox(
            height: 180,
            child: Row(
              children: [
                // Y-Axis labels
                Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: yLabels
                      .map(
                        (lbl) => Text(
                          lbl,
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppTheme.textSecondaryColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(width: 14),
                // Chart Canvas
                Expanded(
                  child: CustomPaint(
                    painter: LineChartPainter(
                      weeklyData,
                      maxY: maxY,
                      selectedIndex: selectedDayIndex,
                      todayIndex: todayIndex,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Weekday Interactive Selector Strip
          LayoutBuilder(
            builder: (context, constraints) {
              return Row(
                children: List.generate(weekdays.length, (index) {
                  final day = weekdays[index];
                  final bool isSelected = index == selectedDayIndex;
                  final bool isToday = index == todayIndex;
                  final int count = weeklyData.length > index ? weeklyData[index].toInt() : 0;

                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: isMobile ? 1.5 : 2.5),
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _selectedStaffOverviewDayIndex = index;
                          });
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppTheme.primaryColor
                                : (isToday
                                    ? AppTheme.secondaryColor.withValues(alpha: 0.1)
                                    : const Color(0xFFF8FAFC)),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected
                                  ? AppTheme.primaryColor
                                  : (isToday
                                      ? AppTheme.secondaryColor
                                      : AppTheme.borderColor),
                              width: isSelected || isToday ? 1.5 : 1.0,
                            ),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: AppTheme.primaryColor.withValues(alpha: 0.25),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      day,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: isSelected
                                            ? Colors.white
                                            : (isToday
                                                ? AppTheme.secondaryColor
                                                : AppTheme.textPrimaryColor),
                                      ),
                                    ),
                                    if (isToday) ...[
                                      const SizedBox(width: 3),
                                      Container(
                                        width: 5,
                                        height: 5,
                                        decoration: BoxDecoration(
                                          color: isSelected ? Colors.white : AppTheme.secondaryColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: isMobile ? 4 : 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? Colors.white.withValues(alpha: 0.22)
                                      : (isToday
                                          ? AppTheme.secondaryColor.withValues(alpha: 0.2)
                                          : Colors.white),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: isSelected
                                        ? Colors.white.withValues(alpha: 0.3)
                                        : AppTheme.borderColor.withValues(alpha: 0.7),
                                    width: 0.8,
                                  ),
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '$count',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: isSelected
                                          ? Colors.white
                                          : (isToday
                                              ? AppTheme.secondaryColor
                                              : AppTheme.textPrimaryColor),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              );
            },
          ),

          const SizedBox(height: 20),

          // Detailed Selected Day Breakdown Card
          _buildStaffDayBreakdownPanel(
            selectedDayFull: selectedDayFull,
            selectedDayAbbr: selectedDayAbbr,
            isSelectedToday: isSelectedToday,
            breakdown: breakdown,
            isMobile: isMobile,
          ),
        ],
      ),
    );
  }

  Widget _buildStaffDayBreakdownPanel({
    required String selectedDayFull,
    required String selectedDayAbbr,
    required bool isSelectedToday,
    required Map<String, dynamic> breakdown,
    required bool isMobile,
  }) {
    final List<UserModel> allDoctors = (breakdown['doctors'] as List<UserModel>?) ?? [];
    final List<UserModel> allNurses = (breakdown['nurses'] as List<UserModel>?) ?? [];
    final List<UserModel> allSupport = (breakdown['support'] as List<UserModel>?) ?? [];
    final List<UserModel> allOffDuty = (breakdown['offDuty'] as List<UserModel>?) ?? [];

    final bool showDoctors = _selectedStaffOverviewFilter == 'This Week' ||
        _selectedStaffOverviewFilter == 'Doctors';
    final bool showNurses = _selectedStaffOverviewFilter == 'This Week' ||
        _selectedStaffOverviewFilter == 'Nurses';
    final bool showSupport = _selectedStaffOverviewFilter == 'This Week' ||
        _selectedStaffOverviewFilter == 'Admin & Support';

    final int totalOnDuty = (breakdown['totalOnDuty'] as int?) ?? 0;
    final int totalOffDuty = (breakdown['totalOffDuty'] as int?) ?? 0;

    final Widget onDutyBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.secondaryColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '$totalOnDuty On Duty',
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: AppTheme.secondaryColor,
        ),
      ),
    );

    final Widget offDutyBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '$totalOffDuty Off Duty',
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: AppTheme.textSecondaryColor,
        ),
      ),
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Breakdown Header
          LayoutBuilder(
            builder: (context, constraints) {
              final Widget titleRow = Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.calendar_month_outlined,
                      size: 16,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$selectedDayFull Roster ${isSelectedToday ? '(Today)' : ''}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: AppTheme.textPrimaryColor,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              );

              if (isMobile || constraints.maxWidth < 380) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    titleRow,
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [onDutyBadge, offDutyBadge],
                    ),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: titleRow),
                  const SizedBox(width: 8),
                  onDutyBadge,
                  const SizedBox(width: 6),
                  offDutyBadge,
                ],
              );
            },
          ),

          const SizedBox(height: 14),

          // Sunday Hospital Notice Banner
          if (selectedDayAbbr == 'Sun') ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline,
                    color: AppTheme.primaryColor,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sunday Hospital Operational Schedule',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Routine Outpatient Department (OPD) & administrative offices are closed on Sundays. Inpatient rounds, ICU nursing, and Emergency Room (ER) attendances operate under emergency on-call rotation.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF334155),
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          // Doctors Section
          if (showDoctors && allDoctors.isNotEmpty) ...[
            _buildStaffRoleSectionHeader(
              title: 'Doctors On Duty',
              count: allDoctors.length,
              icon: Icons.medical_services_outlined,
              iconColor: AppTheme.primaryColor,
            ),
            const SizedBox(height: 8),
            _buildStaffBadgeGrid(
              allDoctors.map((doc) {
                final spec = doc.specialization != null && doc.specialization!.isNotEmpty
                    ? doc.specialization!
                    : 'General Physician';
                return _buildStaffMemberBadge(
                  name: 'Dr. ${doc.fullname}',
                  subtitle: spec,
                  role: 'Doctor',
                  isOnDuty: true,
                  roleColor: AppTheme.primaryColor,
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
          ],

          // Nurses Section
          if (showNurses && allNurses.isNotEmpty) ...[
            _buildStaffRoleSectionHeader(
              title: 'Nurses On Duty',
              count: allNurses.length,
              icon: Icons.health_and_safety_outlined,
              iconColor: AppTheme.secondaryColor,
            ),
            const SizedBox(height: 8),
            _buildStaffBadgeGrid(
              allNurses.map((nurse) {
                return _buildStaffMemberBadge(
                  name: nurse.fullname,
                  subtitle: nurse.shiftType != null && nurse.shiftType!.isNotEmpty
                      ? '${nurse.shiftType} Shift'
                      : 'Staff Nurse',
                  role: 'Nurse',
                  isOnDuty: true,
                  roleColor: AppTheme.secondaryColor,
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
          ],

          // Admin & Support Staff Section
          if (showSupport && allSupport.isNotEmpty) ...[
            _buildStaffRoleSectionHeader(
              title: 'Admin & Support Staff On Duty',
              count: allSupport.length,
              icon: Icons.admin_panel_settings_outlined,
              iconColor: AppTheme.warningColor,
            ),
            const SizedBox(height: 8),
            _buildStaffBadgeGrid(
              allSupport.map((staff) {
                return _buildStaffMemberBadge(
                  name: staff.fullname,
                  subtitle: staff.role,
                  role: staff.role,
                  isOnDuty: true,
                  roleColor: AppTheme.warningColor,
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
          ],

          // Scheduled Off Section (only when not Sunday, as Sunday banner covers all)
          if (selectedDayAbbr != 'Sun' && allOffDuty.isNotEmpty) ...[
            _buildStaffRoleSectionHeader(
              title: 'Scheduled Off Duty',
              count: allOffDuty.length,
              icon: Icons.event_busy_outlined,
              iconColor: const Color(0xFF94A3B8),
            ),
            const SizedBox(height: 8),
            _buildStaffBadgeGrid(
              allOffDuty.map((staff) {
                final reason = _getUserOffReason(staff, selectedDayAbbr);
                return _buildStaffMemberBadge(
                  name: staff.role == 'Doctor' ? 'Dr. ${staff.fullname}' : staff.fullname,
                  subtitle: '${staff.role} • $reason',
                  role: staff.role,
                  isOnDuty: false,
                  roleColor: const Color(0xFF64748B),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStaffBadgeGrid(List<Widget> badges) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double maxWidth = constraints.maxWidth;
        final int crossAxisCount = maxWidth < 340 ? 1 : (maxWidth < 700 ? 2 : (maxWidth < 1050 ? 3 : 4));
        final double itemWidth = (maxWidth - (crossAxisCount - 1) * 8) / crossAxisCount;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: badges.map((b) => SizedBox(width: itemWidth, child: b)).toList(),
        );
      },
    );
  }

  Widget _buildStaffRoleSectionHeader({
    required String title,
    required int count,
    required IconData icon,
    required Color iconColor,
  }) {
    return Row(
      children: [
        Icon(icon, size: 15, color: iconColor),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppTheme.textPrimaryColor,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: iconColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStaffMemberBadge({
    required String name,
    required String subtitle,
    required String role,
    required bool isOnDuty,
    required Color roleColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isOnDuty
              ? AppTheme.borderColor
              : const Color(0xFFCBD5E1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: isOnDuty
                ? roleColor.withValues(alpha: 0.12)
                : const Color(0xFFF1F5F9),
            child: Text(
              name.replaceAll('Dr. ', '').isNotEmpty
                  ? name.replaceAll('Dr. ', '')[0].toUpperCase()
                  : '?',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
                color: isOnDuty ? roleColor : const Color(0xFF64748B),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: isOnDuty ? AppTheme.textPrimaryColor : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    color: isOnDuty ? AppTheme.textSecondaryColor : const Color(0xFF94A3B8),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
            decoration: BoxDecoration(
              color: isOnDuty
                  ? AppTheme.secondaryColor.withValues(alpha: 0.1)
                  : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              isOnDuty ? 'On Duty' : 'Off',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.bold,
                color: isOnDuty ? AppTheme.secondaryColor : const Color(0xFF94A3B8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Shift Allocation and Management UI ──────────────────────────────────────

  Widget _buildSubTabButton(int index, String label, IconData icon) {
    final bool isSelected = _shiftManagementSubTab == index;
    return GestureDetector(
      onTap: () {
        setState(() {
          _shiftManagementSubTab = index;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppTheme.primaryColor.withOpacity(0.3),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? Colors.white : Colors.grey.shade600,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: isSelected ? Colors.white : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShiftManagement(bool isMobile) {
    if (_isLoadingShifts && _shifts.isEmpty && _allocations.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16.0 : 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Text(
                          'Shift Allocation',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: AppTheme.primaryColor.withOpacity(0.2),
                            ),
                          ),
                          child: const Text(
                            'IPD Only',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Define shift schedules and allocate nurses to active shifts. Shift allocation is for IPD only.',
                      style: TextStyle(
                        color: AppTheme.textSecondaryColor,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _showAllocateNurseDialog,
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text(
                              'Allocate Nurse (Daily)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryColor,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        IconButton(
                          icon: const Icon(
                            Icons.refresh,
                            color: AppTheme.primaryColor,
                          ),
                          onPressed: _loadShiftData,
                          tooltip: 'Refresh Shift Data',
                        ),
                      ],
                    ),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const Text(
                                'Shift Allocation',
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryColor.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: AppTheme.primaryColor.withOpacity(0.2),
                                  ),
                                ),
                                child: const Text(
                                  'IPD Only',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Define shift schedules and allocate nurses to active shifts. Shift allocation is for IPD only.',
                            style: TextStyle(
                              color: AppTheme.textSecondaryColor,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _showAllocateNurseDialog,
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text(
                            'Allocate Nurse (Daily)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryColor,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        IconButton(
                          icon: const Icon(
                            Icons.refresh,
                            color: AppTheme.primaryColor,
                          ),
                          onPressed: _loadShiftData,
                          tooltip: 'Refresh Shift Data',
                        ),
                      ],
                    ),
                  ],
                ),
          const SizedBox(height: 16),
          // Informational Notice Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: const Color(0xFFBFDBFE),
              ),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 18,
                  color: AppTheme.primaryColor,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Shift allocation is for IPD only.',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          if (isMobile) ...[
            _buildShiftDefinitionsCard(),
            const SizedBox(height: 24),
            _buildWeeklyRostersCard(isMobile),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 1, child: _buildShiftDefinitionsCard()),
                const SizedBox(width: 24),
                Expanded(flex: 2, child: _buildWeeklyRostersCard(isMobile)),
              ],
            ),
          const SizedBox(height: 24),
          // History/Allocation Logs
          _buildAllocationLogsCard(),
        ],
      ),
    );
  }

  Map<String, dynamic> _getShiftTheme(Map<String, dynamic> shift) {
    final name = (shift['name'] ?? '').toString().toLowerCase();
    final startTime = (shift['start_time'] ?? '').toString();

    if (name.contains('morning') ||
        name.contains('morn') ||
        startTime.startsWith('06') ||
        startTime.startsWith('07') ||
        startTime.startsWith('08')) {
      return {
        'bg': const Color(0xFFFFFBEB), // Soft amber
        'text': const Color(0xFFB45309),
        'icon': Icons.wb_sunny_rounded,
        'border': const Color(0xFFFDE68A),
      };
    } else if (name.contains('evening') ||
        name.contains('afternoon') ||
        name.contains('eve') ||
        startTime.startsWith('14') ||
        startTime.startsWith('15') ||
        startTime.startsWith('16')) {
      return {
        'bg': const Color(0xFFFDF2F8), // Soft pink/rose
        'text': const Color(0xFFBE185D),
        'icon': Icons.wb_twilight_rounded,
        'border': const Color(0xFFFBCFE8),
      };
    } else if (name.contains('night') ||
        startTime.startsWith('22') ||
        startTime.startsWith('23') ||
        startTime.startsWith('20')) {
      return {
        'bg': const Color(0xFFEEF2FF), // Soft indigo
        'text': const Color(0xFF4338CA),
        'icon': Icons.dark_mode_rounded,
        'border': const Color(0xFFC7D2FE),
      };
    } else {
      return {
        'bg': const Color(0xFFECFDF5), // Soft emerald
        'text': const Color(0xFF047857),
        'icon': Icons.schedule_rounded,
        'border': const Color(0xFFA7F3D0),
      };
    }
  }

  Map<String, dynamic> _getWardInfo(String wardName) {
    final name = wardName.toLowerCase();
    if (name.contains('general')) {
      return {
        'icon': Icons.hotel_rounded,
        'color': const Color(0xFF0284C7), // Sky Blue
        'bg': const Color(0xFFF0F9FF),
      };
    } else if (name.contains('icu')) {
      return {
        'icon': Icons.local_hospital_rounded,
        'color': const Color(0xFFE11D48), // Rose
        'bg': const Color(0xFFFFF1F2),
      };
    } else if (name.contains('private') && !name.contains('semi')) {
      return {
        'icon': Icons.meeting_room_rounded,
        'color': const Color(0xFF7C3AED), // Violet
        'bg': const Color(0xFFF5F3FF),
      };
    } else if (name.contains('semi')) {
      return {
        'icon': Icons.people_rounded,
        'color': const Color(0xFF059669), // Emerald
        'bg': const Color(0xFFECFDF5),
      };
    } else {
      return {
        'icon': Icons.business_rounded,
        'color': const Color(0xFF4B5563), // Slate
        'bg': const Color(0xFFF3F4F6),
      };
    }
  }

  Widget _buildAssignedNurseChip(
    String nurseName,
    int rosterId, {
    bool isReadOnly = false,
    String? ward,
    Map<String, dynamic>? shift,
  }) {
    final avatarColors = AppTheme.getAvatarColors(nurseName);

    return Tooltip(
      message: isReadOnly
          ? nurseName
          : 'Click to manage daily shifts or substitute single-day leave',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: (!isReadOnly && ward != null && shift != null)
              ? () => _showSlotDaysManagementDialog(ward, shift, rosterId)
              : null,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: isReadOnly
                  ? const Color(0xFFF1F5F9)
                  : AppTheme.primaryColor.withOpacity(0.06),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isReadOnly
                    ? Colors.grey.shade300
                    : AppTheme.primaryColor.withOpacity(0.2),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 11,
                  backgroundColor:
                      isReadOnly ? Colors.grey.shade400 : avatarColors['bg'],
                  child: Text(
                    nurseName.isNotEmpty
                        ? nurseName.substring(0, 1).toUpperCase()
                        : 'N',
                    style: TextStyle(
                      color: isReadOnly ? Colors.white : avatarColors['text'],
                      fontWeight: FontWeight.bold,
                      fontSize: 9,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    nurseName,
                    style: TextStyle(
                      color: isReadOnly
                          ? AppTheme.textPrimaryColor
                          : AppTheme.primaryColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (!isReadOnly) ...[
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: () {
                      if (ward != null && shift != null) {
                        _showSlotActionOptionsDialog(
                            ward, shift, rosterId, nurseName);
                      } else {
                        _deleteRosterEntry(rosterId);
                      }
                    },
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: Icon(
                        Icons.cancel,
                        size: 14,
                        color: Colors.redAccent.shade400,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showSlotActionOptionsDialog(
    String ward,
    Map<String, dynamic> shift,
    int rosterId,
    String nurseName,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.edit_calendar_rounded,
                color: AppTheme.primaryColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Manage $ward Ward (${shift['name'] ?? 'Shift'})',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$nurseName is assigned to this slot for the week.',
              style: const TextStyle(
                  fontSize: 13, color: AppTheme.textPrimaryColor),
            ),
            const SizedBox(height: 12),
            const Text(
              'Choose an option:',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondaryColor),
            ),
            const SizedBox(height: 12),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: AppTheme.primaryColor.withOpacity(0.3)),
              ),
              tileColor: AppTheme.primaryColor.withOpacity(0.04),
              leading: const Icon(Icons.event_repeat_rounded,
                  color: AppTheme.primaryColor),
              title: const Text('Manage Single Day (Leave / Substitution)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              subtitle: const Text(
                  'Substitute nurse or mark leave for a specific day only without resetting the full week',
                  style: TextStyle(fontSize: 11)),
              onTap: () {
                ModalHistoryHelper.skipNextHistoryBack();
                Navigator.pop(ctx);
                _showSlotDaysManagementDialog(ward, shift, rosterId);
              },
            ),
            const SizedBox(height: 8),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: Colors.red.shade200),
              ),
              tileColor: Colors.red.shade50.withOpacity(0.4),
              leading: const Icon(Icons.delete_sweep_rounded,
                  color: Colors.redAccent),
              title: const Text('Clear Entire Week',
                  style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: Colors.redAccent)),
              subtitle: const Text(
                  'Removes nurse assignment across all 7 days of this week',
                  style: TextStyle(fontSize: 11)),
              onTap: () {
                ModalHistoryHelper.skipNextHistoryBack();
                Navigator.pop(ctx);
                _deleteRosterEntry(rosterId);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              ModalHistoryHelper.skipNextHistoryBack();
              Navigator.pop(ctx);
            },
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showSlotDaysManagementDialog(
    String ward,
    Map<String, dynamic> shift,
    int rosterId,
  ) {
    final shiftId = shift['id'];
    final shiftName = shift['name'] ?? 'Shift';
    final weekStartStr = DateFormat('dd MMM').format(_selectedRosterWeekStart);
    final weekEndStr = DateFormat('dd MMM yyyy')
        .format(_selectedRosterWeekStart.add(const Duration(days: 6)));

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (stfCtx, setStfState) {
            final days = List.generate(
                7, (i) => _selectedRosterWeekStart.add(Duration(days: i)));

            return AlertDialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.calendar_view_week_rounded,
                        color: AppTheme.primaryColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$ward Ward - $shiftName',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Weekly Roster: $weekStartStr - $weekEndStr',
                          style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondaryColor,
                              fontWeight: FontWeight.normal),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20, color: AppTheme.textSecondaryColor),
                    tooltip: 'Close',
                    onPressed: () {
                      ModalHistoryHelper.skipNextHistoryBack();
                      Navigator.pop(dialogCtx);
                    },
                  ),
                ],
              ),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.info_outline,
                                size: 16, color: AppTheme.primaryColor),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Manage daily assignments below. Substituting or unassigning a nurse on a single day (e.g. for leave) preserves the rest of the week.',
                                style: TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.textPrimaryColor),
                              ),
                            ),
                          ],
                        ),
                      ),
                      ...days.map((dayDate) {
                        final dateStr =
                            DateFormat('yyyy-MM-dd').format(dayDate);
                        final dayName = DateFormat('EEEE').format(dayDate);
                        final displayDate =
                            DateFormat('dd MMM').format(dayDate);

                        final dayAlloc = _rosters.firstWhere(
                          (r) =>
                              r['ward_type'] == ward &&
                              r['shift_id'] == shiftId &&
                              (r['allocation_date']
                                      ?.toString()
                                      .startsWith(dateStr) ??
                                  false),
                          orElse: () => {},
                        );

                        final bool hasAlloc = dayAlloc.isNotEmpty;
                        final String nurseName = hasAlloc
                            ? (dayAlloc['nurse_name'] ?? 'Assigned')
                            : '';
                        final avatarColors =
                            hasAlloc ? AppTheme.getAvatarColors(nurseName) : null;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: hasAlloc ? Colors.white : Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: hasAlloc
                                  ? Colors.grey.shade200
                                  : Colors.grey.shade300,
                            ),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 110,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      dayName,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13),
                                    ),
                                    Text(
                                      displayDate,
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey.shade600),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: hasAlloc
                                    ? Row(
                                        children: [
                                          CircleAvatar(
                                            radius: 12,
                                            backgroundColor:
                                                avatarColors?['bg'] ??
                                                    AppTheme.primaryColor
                                                        .withOpacity(0.1),
                                            child: Text(
                                              nurseName.isNotEmpty
                                                  ? nurseName
                                                      .substring(0, 1)
                                                      .toUpperCase()
                                                  : 'N',
                                              style: TextStyle(
                                                color: avatarColors?['text'] ??
                                                    AppTheme.primaryColor,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 10,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              nurseName,
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 13),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      )
                                    : Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: Colors.amber.shade50,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              border: Border.all(
                                                  color: Colors.amber.shade200),
                                            ),
                                            child: Text(
                                              'On Leave / Unassigned',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.amber.shade900,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                              if (hasAlloc) ...[
                                IconButton(
                                  icon: const Icon(Icons.swap_horiz_rounded,
                                      size: 18, color: AppTheme.primaryColor),
                                  tooltip:
                                      'Substitute Nurse (Single-Day Leave)',
                                  onPressed: () async {
                                    final updated =
                                        await _showSingleDaySubstitutionDialog(
                                      ward,
                                      shift,
                                      dayDate,
                                      currentAlloc: dayAlloc,
                                    );
                                    if (updated == true && dialogCtx.mounted) {
                                      setStfState(() {});
                                    }
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(
                                      Icons.person_off_outlined,
                                      size: 18,
                                      color: Colors.redAccent),
                                  tooltip:
                                      'Mark Leave (Unassign Day Only)',
                                  onPressed: () async {
                                    final removed =
                                        await _unassignSingleDayAllocation(
                                      dayAlloc['id'],
                                      '$dayName ($displayDate)',
                                      nurseName,
                                    );
                                    if (removed == true && dialogCtx.mounted) {
                                      setStfState(() {});
                                    }
                                  },
                                ),
                              ] else ...[
                                TextButton.icon(
                                  icon: const Icon(
                                      Icons.person_add_alt_1_rounded,
                                      size: 15),
                                  label: const Text('Assign',
                                      style: TextStyle(fontSize: 12)),
                                  onPressed: () async {
                                    final updated =
                                        await _showSingleDaySubstitutionDialog(
                                      ward,
                                      shift,
                                      dayDate,
                                      currentAlloc: null,
                                    );
                                    if (updated == true && dialogCtx.mounted) {
                                      setStfState(() {});
                                    }
                                  },
                                ),
                              ],
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton.icon(
                  icon: const Icon(Icons.delete_sweep_rounded,
                      color: Colors.redAccent, size: 16),
                  label: const Text('Clear Entire Week',
                      style: TextStyle(color: Colors.redAccent)),
                  onPressed: () {
                    ModalHistoryHelper.skipNextHistoryBack();
                    Navigator.pop(dialogCtx);
                    _deleteRosterEntry(rosterId);
                  },
                ),
                ElevatedButton(
                  onPressed: () {
                    ModalHistoryHelper.skipNextHistoryBack();
                    Navigator.pop(dialogCtx);
                  },
                  style: AppTheme.primaryButton,
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<bool?> _showSingleDaySubstitutionDialog(
    String ward,
    Map<String, dynamic> shift,
    DateTime date, {
    Map<String, dynamic>? currentAlloc,
  }) async {
    final shiftId = shift['id'];
    final dateStr = DateFormat('yyyy-MM-dd').format(date);
    final displayDate = DateFormat('EEEE, dd MMM yyyy').format(date);
    final String currentNurseName =
        currentAlloc != null ? (currentAlloc['nurse_name'] ?? 'None') : 'None';

    return showDialog<bool>(
      context: context,
      builder: (ctx) {
        String searchQuery = '';
        String? dialogError;
        bool isSaving = false;
        int? savingNurseId;

        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final filteredNurses = _nurses.where((n) {
              return n.fullname
                  .toLowerCase()
                  .contains(searchQuery.toLowerCase());
            }).toList();

            return AlertDialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              title: Row(
                children: [
                  const Icon(Icons.swap_horiz_rounded,
                      color: AppTheme.primaryColor),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          currentAlloc != null
                              ? 'Substitute Nurse (Leave Replacement)'
                              : 'Assign Single-Day Shift',
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '$ward Ward - ${shift['name'] ?? 'Shift'} | $displayDate',
                          style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondaryColor,
                              fontWeight: FontWeight.normal),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (currentAlloc != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.amber.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.person_outline,
                                size: 16, color: Colors.amber.shade900),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Current Nurse on Leave: $currentNurseName. Select a replacement nurse for $displayDate.',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.amber.shade900,
                                    fontWeight: FontWeight.w500),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (dialogError != null) ...[
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppTheme.dangerColor.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: AppTheme.dangerColor.withOpacity(0.4)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.error_outline,
                                size: 18, color: AppTheme.dangerColor),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                dialogError!,
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: AppTheme.dangerColor),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    TextField(
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Search replacement nurse...',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide:
                              const BorderSide(color: AppTheme.primaryColor),
                        ),
                      ),
                      onChanged: (val) {
                        setDialogState(() {
                          searchQuery = val;
                          dialogError = null;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    if (filteredNurses.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'No nurses found',
                          style: TextStyle(
                              color: Colors.grey.shade500, fontSize: 13),
                        ),
                      )
                    else
                      Container(
                        constraints: const BoxConstraints(maxHeight: 260),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: filteredNurses.length,
                          itemBuilder: (listCtx, index) {
                            final nurse = filteredNurses[index];
                            final avatarColors =
                                AppTheme.getAvatarColors(nurse.fullname);

                            // Check conflict on this specific date
                            final conflict = _allocations.firstWhere(
                              (a) =>
                                  a['nurse_id']?.toString() ==
                                      nurse.id.toString() &&
                                  (a['allocation_date']
                                          ?.toString()
                                          .startsWith(dateStr) ??
                                      false) &&
                                  !(a['ward_type']?.toString().toLowerCase() ==
                                          ward.toLowerCase() &&
                                      a['shift_id']?.toString() ==
                                          shiftId.toString()),
                              orElse: () => {},
                            );
                            final bool hasConflict = conflict.isNotEmpty;
                            final bool isCurrent = currentAlloc != null &&
                                currentAlloc['nurse_id']?.toString() ==
                                    nurse.id.toString();

                            return Card(
                              elevation: 0,
                              color: hasConflict
                                  ? AppTheme.dangerColor.withOpacity(0.04)
                                  : isCurrent
                                      ? Colors.grey.shade100
                                      : Colors.transparent,
                              margin: const EdgeInsets.only(bottom: 6),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: isSaving || isCurrent
                                    ? null
                                    : () async {
                                        if (hasConflict) {
                                          setDialogState(() {
                                            dialogError =
                                                '${nurse.fullname} is already assigned to ${conflict['ward_type']} Ward (${conflict['shift_name']}) on $dateStr. A staff member cannot be assigned to multiple shifts on the same day.';
                                          });
                                          return;
                                        }

                                        setDialogState(() {
                                          isSaving = true;
                                          savingNurseId = nurse.id;
                                          dialogError = null;
                                        });

                                        try {
                                          await _shiftCtrl.createAllocation(
                                              nurse.id,
                                              shiftId,
                                              ward,
                                              dateStr);
                                          if (dialogCtx.mounted) {
                                            ModalHistoryHelper.skipNextHistoryBack();
                                            Navigator.pop(dialogCtx, true);
                                          }
                                          await _loadShiftData();
                                          if (mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Successfully assigned ${nurse.fullname} for $displayDate. Remaining weekly schedule preserved.',
                                                ),
                                                backgroundColor: Colors.green,
                                              ),
                                            );
                                          }
                                        } catch (e) {
                                          final cleanMsg = e
                                              .toString()
                                              .replaceAll('Exception: ', '')
                                              .replaceAll('Error: ', '')
                                              .trim();
                                          if (dialogCtx.mounted) {
                                            setDialogState(() {
                                              isSaving = false;
                                              savingNurseId = null;
                                              dialogError = cleanMsg.isNotEmpty
                                                  ? cleanMsg
                                                  : 'Failed to substitute nurse.';
                                            });
                                          }
                                        }
                                      },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 10),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 14,
                                        backgroundColor: avatarColors['bg'],
                                        child: Text(
                                          nurse.fullname.isNotEmpty
                                              ? nurse.fullname[0].toUpperCase()
                                              : 'N',
                                          style: TextStyle(
                                            color: avatarColors['text'],
                                            fontWeight: FontWeight.bold,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              nurse.fullname,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13,
                                                color: hasConflict
                                                    ? AppTheme.dangerColor
                                                    : isCurrent
                                                        ? Colors.grey.shade600
                                                        : AppTheme
                                                            .textPrimaryColor,
                                              ),
                                            ),
                                            if (isCurrent)
                                              const Text(
                                                'Currently assigned (on leave)',
                                                style: TextStyle(
                                                    fontSize: 11,
                                                    color: Colors.grey),
                                              )
                                            else if (hasConflict)
                                              Text(
                                                'Busy: ${conflict['ward_type']} Ward (${conflict['shift_name']})',
                                                style: const TextStyle(
                                                    fontSize: 11,
                                                    color:
                                                        AppTheme.dangerColor),
                                              ),
                                          ],
                                        ),
                                      ),
                                      if (isSaving &&
                                          savingNurseId == nurse.id)
                                        const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2),
                                        )
                                      else if (!hasConflict && !isCurrent)
                                        const Icon(
                                          Icons.check_circle_outline,
                                          color: AppTheme.primaryColor,
                                          size: 18,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () {
                          ModalHistoryHelper.skipNextHistoryBack();
                          Navigator.pop(dialogCtx, false);
                        },
                  child: const Text('Cancel'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<bool?> _unassignSingleDayAllocation(
    int allocId,
    String displayDate,
    String nurseName,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Mark Single-Day Leave'),
        content: Text(
          'Unassign $nurseName for $displayDate?\n\nThis will remove the shift allocation for this single day only. All other days of this week will remain intact.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              ModalHistoryHelper.skipNextHistoryBack();
              Navigator.pop(ctx, false);
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              ModalHistoryHelper.skipNextHistoryBack();
              Navigator.pop(ctx, true);
            },
            style: AppTheme.dangerButton,
            child: const Text('Confirm Leave'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _shiftCtrl.deleteAllocation(allocId);
        setState(() {
          _allocations.removeWhere((a) => a['id'] == allocId);
          _rosters.removeWhere((r) => r['id'] == allocId);
        });
        await _loadRosterData();
        final allocs = await _shiftCtrl.fetchAllocations();
        if (mounted) {
          setState(
              () => _allocations = List<Map<String, dynamic>>.from(allocs));
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Single-day leave marked for $nurseName ($displayDate). Remaining weekly schedule preserved.',
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
        return true;
      } catch (e) {
        if (mounted) {
          final cleanMsg = e.toString().replaceAll('Exception: ', '').trim();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(cleanMsg.isNotEmpty ? cleanMsg : 'Error marking leave.'),
              backgroundColor: AppTheme.dangerColor,
            ),
          );
        }
      }
    }
    return false;
  }

  void _showSubstituteNurseDialog(Map<String, dynamic> alloc) {
    final ward = alloc['ward_type']?.toString() ?? 'General';
    final shiftId = alloc['shift_id'];
    final shift = _shifts.firstWhere(
      (s) => s['id'] == shiftId,
      orElse: () => {
        'id': shiftId,
        'name': alloc['shift_name'] ?? 'Shift',
      },
    );
    final allocDateStr = alloc['allocation_date']?.toString() ?? '';
    DateTime date = DateTime.now();
    try {
      if (allocDateStr.isNotEmpty) {
        date = DateTime.parse(allocDateStr);
      }
    } catch (_) {}

    _showSingleDaySubstitutionDialog(ward, shift, date, currentAlloc: alloc);
  }

  Widget _buildAssignNurseButton(
    String ward,
    int shiftId, {
    bool isReadOnly = false,
  }) {
    if (isReadOnly) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.lock_outline,
              size: 12,
              color: Colors.grey.shade500,
            ),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                'Locked',
                style: TextStyle(
                  color: Colors.grey.shade500,
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => _showNurseSelectionDialog(ward, shiftId),
        child: CustomPaint(
          painter: DashedBorderPainter(
            color: AppTheme.primaryColor.withOpacity(0.4),
            strokeWidth: 1.2,
            borderRadius: 20,
            dash: 4.0,
            gap: 3.0,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.add,
                  size: 13,
                  color: AppTheme.primaryColor.withOpacity(0.7),
                ),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    'Assign',
                    style: TextStyle(
                      color: AppTheme.primaryColor.withOpacity(0.8),
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showNurseSelectionDialog(String ward, int shiftId) {
    showDialog(
      context: context,
      builder: (ctx) {
        String searchQuery = '';
        String? dialogError;
        bool isSaving = false;
        int? savingNurseId;
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final filteredNurses = _nurses.where((n) {
              return n.fullname.toLowerCase().contains(
                searchQuery.toLowerCase(),
              );
            }).toList();

            return AlertDialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  const Icon(
                    Icons.assignment_ind_rounded,
                    color: AppTheme.primaryColor,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Assign Nurse to $ward Ward',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 380,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (dialogError != null) ...[
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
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
                                dialogError!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppTheme.dangerColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    TextField(
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Search by nurse name...',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(
                            color: AppTheme.primaryColor,
                          ),
                        ),
                      ),
                      onChanged: (val) {
                        setDialogState(() {
                          searchQuery = val;
                          dialogError = null;
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    if (filteredNurses.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'No nurses found',
                          style: TextStyle(
                            color: Colors.grey.shade500,
                            fontSize: 13,
                          ),
                        ),
                      )
                    else
                      Container(
                        constraints: const BoxConstraints(maxHeight: 250),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: filteredNurses.length,
                          itemBuilder: (listCtx, index) {
                            final nurse = filteredNurses[index];
                            final avatarColors = AppTheme.getAvatarColors(
                              nurse.fullname,
                            );

                            final existingRoster = _rosters.firstWhere(
                              (r) =>
                                  r['nurse_id']?.toString() == nurse.id.toString() &&
                                  !(r['ward_type']?.toString().toLowerCase() == ward.toLowerCase() &&
                                      r['shift_id']?.toString() == shiftId.toString()),
                              orElse: () => {},
                            );
                            final bool isAlreadyAssigned =
                                existingRoster.isNotEmpty;

                            return Card(
                              elevation: 0,
                              color: isAlreadyAssigned
                                  ? AppTheme.dangerColor.withOpacity(0.04)
                                  : Colors.transparent,
                              margin: const EdgeInsets.only(bottom: 6),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: isSaving
                                    ? null
                                    : () async {
                                        if (isAlreadyAssigned) {
                                          setDialogState(() {
                                            dialogError =
                                                '${nurse.fullname} is already assigned to ${existingRoster['ward_type']} Ward (${existingRoster['shift_name']}) for this week. A staff member cannot be assigned to multiple shifts on the same day.';
                                          });
                                          return;
                                        }
                                        setDialogState(() {
                                          isSaving = true;
                                          savingNurseId = nurse.id;
                                          dialogError = null;
                                        });
                                        try {
                                          await _saveRosterEntry(nurse.id, shiftId, ward);
                                          if (dialogCtx.mounted) {
                                            ModalHistoryHelper.skipNextHistoryBack();
                                            Navigator.pop(dialogCtx);
                                          }
                                        } catch (e) {
                                          final cleanMsg = e
                                              .toString()
                                              .replaceAll('Exception: ', '')
                                              .replaceAll('Error: ', '')
                                              .trim();
                                          if (dialogCtx.mounted) {
                                            setDialogState(() {
                                              isSaving = false;
                                              savingNurseId = null;
                                              dialogError = cleanMsg.isNotEmpty
                                                  ? cleanMsg
                                                  : 'Failed to save roster entry.';
                                            });
                                          }
                                        }
                                      },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 10,
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 16,
                                        backgroundColor: avatarColors['bg'],
                                        child: Text(
                                          nurse.fullname.isNotEmpty
                                              ? nurse.fullname
                                                    .substring(0, 1)
                                                    .toUpperCase()
                                              : 'N',
                                          style: TextStyle(
                                            color: avatarColors['text'],
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              nurse.fullname,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13,
                                                color:
                                                    AppTheme.textPrimaryColor,
                                              ),
                                            ),
                                            if (isAlreadyAssigned) ...[
                                              const SizedBox(height: 3),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.amber.shade50,
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                  border: Border.all(
                                                    color:
                                                        Colors.amber.shade300,
                                                  ),
                                                ),
                                                child: Text(
                                                  'Assigned: ${existingRoster['ward_type']} (${existingRoster['shift_name']})',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                    color:
                                                        Colors.amber.shade900,
                                                  ),
                                                ),
                                              ),
                                            ] else if (nurse.staffUniqueId != null &&
                                                nurse
                                                    .staffUniqueId!
                                                    .isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                nurse.staffUniqueId!,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: AppTheme
                                                      .textSecondaryColor,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      if (isSaving && savingNurseId == nurse.id)
                                        const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: AppTheme.primaryColor,
                                          ),
                                        )
                                      else if (isAlreadyAssigned)
                                        const Icon(
                                          Icons.block_rounded,
                                          size: 18,
                                          color: AppTheme.dangerColor,
                                        )
                                      else
                                        const Icon(
                                          Icons.chevron_right,
                                          size: 16,
                                          color: Colors.grey,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    ModalHistoryHelper.skipNextHistoryBack();
                    Navigator.pop(ctx);
                  },
                  child: const Text('Cancel'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _autoAllocateThisWeek() async {
    if (_isPastRosterWeek) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cannot allocate shifts for past weeks. Past rosters are locked in read-only mode.'),
          backgroundColor: AppTheme.dangerColor,
        ),
      );
      return;
    }

    if (_nurses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No nurses available in the system.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (_shifts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No shifts defined in the system. Please define shifts first.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Confirm dialog
    final weekStartStr = DateFormat('dd MMM').format(_selectedRosterWeekStart);
    final weekEndStr = DateFormat(
      'dd MMM yyyy',
    ).format(_selectedRosterWeekStart.add(const Duration(days: 6)));

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.auto_awesome, color: AppTheme.primaryColor),
            const SizedBox(width: 10),
            const Text(
              'Auto-Allocate This Week',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Text(
            'This will automatically assign shifts for the selected week ($weekStartStr - $weekEndStr) '
            'using the available nurses in the system.\n\n'
            'Staff members will be fairly distributed with at most one shift per day to prevent double-booking.\n\n'
            'Existing assignments in this week will be overwritten.\n\n'
            'Do you want to proceed?',
            softWrap: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              ModalHistoryHelper.skipNextHistoryBack();
              Navigator.pop(ctx, false);
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              ModalHistoryHelper.skipNextHistoryBack();
              Navigator.pop(ctx, true);
            },
            child: const Text('Allocate Automatically'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final targetWeekStartStr = DateFormat(
      'yyyy-MM-dd',
    ).format(_selectedRosterWeekStart);
    setState(() => _isLoadingShifts = true);

    try {
      final res = await _shiftCtrl.autoAllocateRosters(targetWeekStartStr);
      await _loadRosterData();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              res['message'] ?? 'Successfully allocated shifts for this week!',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      final cleanMsg = e.toString().replaceAll('Exception: ', '').trim();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(cleanMsg.isNotEmpty ? cleanMsg : 'Failed to auto-allocate shifts.'),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingShifts = false);
      }
    }
  }

  Future<void> _autoShuffleNextWeek() async {
    final nextWeekStart = _selectedRosterWeekStart.add(const Duration(days: 7));
    if (nextWeekStart.isBefore(_currentWeekStart)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cannot allocate shifts for past weeks. Past rosters are locked in read-only mode.'),
          backgroundColor: AppTheme.dangerColor,
        ),
      );
      return;
    }

    final WARD_TYPES = ['General', 'ICU', 'Private', 'Semi-Private'];

    // 1. Collect active assignments of the current week
    List<Map<String, dynamic>> activeSlots = [];
    for (final ward in WARD_TYPES) {
      for (final shift in _shifts) {
        final roster = _getWeeklyRoster(ward, shift['id']);
        if (roster.isNotEmpty) {
          activeSlots.add({
            'ward': ward,
            'shift_id': shift['id'],
            'nurse_id': roster['nurse_id'],
            'nurse_name': roster['nurse_name'],
          });
        }
      }
    }

    bool isEmptyRoster = false;
    if (activeSlots.isEmpty) {
      isEmptyRoster = true;
      if (_nurses.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No nurses available in the system.'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      for (final ward in WARD_TYPES) {
        for (final shift in _shifts) {
          activeSlots.add({
            'ward': ward,
            'shift_id': shift['id'],
            'nurse_id': 0,
            'nurse_name': 'Unassigned',
          });
        }
      }
    }

    // 2. Confirm dialog with the user showing next week's dates
    final nextWeekStartStr = DateFormat('dd MMM').format(nextWeekStart);
    final nextWeekEndStr = DateFormat(
      'dd MMM yyyy',
    ).format(nextWeekStart.add(const Duration(days: 6)));

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.shuffle_rounded, color: AppTheme.primaryColor),
            const SizedBox(width: 10),
            Text(
              isEmptyRoster
                  ? 'Auto-Allocate Next Week'
                  : 'Auto-Shuffle Next Week',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Text(
          isEmptyRoster
              ? 'This will automatically allocate shifts for the next week ($nextWeekStartStr - $nextWeekEndStr) '
                    'using the available nurses in the system.\n\n'
                    'Staff members will be fairly distributed with at most one shift per day to prevent double-booking.\n\n'
                    'Existing assignments in the target week will be overwritten.\n\n'
                    'Do you want to proceed?'
              : 'This will automatically assign shifts for the next week ($nextWeekStartStr - $nextWeekEndStr) '
                    'by shuffling nurse assignments from the current week.\n\n'
                    'Staff members will be fairly distributed with at most one shift per day to prevent double-booking.\n\n'
                    'Existing assignments in the target week will be overwritten.\n\n'
                    'Do you want to proceed?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              ModalHistoryHelper.skipNextHistoryBack();
              Navigator.pop(ctx, false);
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              ModalHistoryHelper.skipNextHistoryBack();
              Navigator.pop(ctx, true);
            },
            child: Text(
              isEmptyRoster ? 'Allocate Automatically' : 'Shuffle & Assign',
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final targetWeekStartStr = DateFormat('yyyy-MM-dd').format(nextWeekStart);

    setState(() => _isLoadingShifts = true);

    try {
      if (isEmptyRoster) {
        final res = await _shiftCtrl.autoAllocateRosters(targetWeekStartStr);
        setState(() {
          _selectedRosterWeekStart = nextWeekStart;
        });
        await _loadRosterData();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(res['message'] ?? 'Successfully allocated shifts for the next week!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        // Shuffle existing unique nurses without double-booking
        final List<int> uniqueNursePool = _nurses.map((n) => n.id).toList()..shuffle();
        final int assignCount = activeSlots.length < uniqueNursePool.length
            ? activeSlots.length
            : uniqueNursePool.length;
        final List<int> finalNurseIds = uniqueNursePool.sublist(0, assignCount);

        int successCount = 0;
        for (int i = 0; i < assignCount; i++) {
          final slot = activeSlots[i];
          final nurseId = finalNurseIds[i];
          await _shiftCtrl.saveRosterEntry(
            nurseId,
            slot['shift_id'],
            slot['ward'],
            targetWeekStartStr,
          );
          successCount++;
        }

        setState(() {
          _selectedRosterWeekStart = nextWeekStart;
        });
        await _loadRosterData();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Successfully shuffled and assigned $successCount shifts for the next week without double-booking!',
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      final cleanMsg = e.toString().replaceAll('Exception: ', '').trim();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(cleanMsg.isNotEmpty ? cleanMsg : 'Error shuffling roster.'),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingShifts = false);
      }
    }
  }

  Widget _buildWeeklyRostersCard(bool isMobile) {
    final WARD_TYPES = ['General', 'ICU', 'Private', 'Semi-Private'];
    final weekStartStr = DateFormat('dd MMM').format(_selectedRosterWeekStart);
    final weekEndStr = DateFormat(
      'dd MMM yyyy',
    ).format(_selectedRosterWeekStart.add(const Duration(days: 6)));

    return Card(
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
            // Header with Week Selector
            isMobile
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.date_range_rounded,
                            color: AppTheme.primaryColor,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Weekly Roster Templates',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _isPastRosterWeek ? null : _autoAllocateThisWeek,
                            icon: const Icon(Icons.auto_awesome, size: 14),
                            label: const Text(
                              'Auto-Allocate This Week',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.primaryColor,
                              side: const BorderSide(
                                color: AppTheme.borderColor,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _isPastRosterWeek ? null : _autoShuffleNextWeek,
                            icon: const Icon(Icons.shuffle_rounded, size: 14),
                            label: const Text(
                              'Shuffle Next Week',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.primaryColor,
                              side: const BorderSide(
                                color: AppTheme.borderColor,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.chevron_left_rounded,
                                    size: 20,
                                    color: AppTheme.primaryColor,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _selectedRosterWeekStart =
                                          _selectedRosterWeekStart.subtract(
                                            const Duration(days: 7),
                                          );
                                    });
                                    _loadRosterData();
                                  },
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.05),
                                        blurRadius: 4,
                                        offset: const Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '$weekStartStr - $weekEndStr',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: AppTheme.primaryColor,
                                        ),
                                      ),
                                      if (_isPastRosterWeek) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.amber.shade100,
                                            borderRadius: BorderRadius.circular(4),
                                            border: Border.all(color: Colors.amber.shade400),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.lock_outline, size: 11, color: Colors.amber.shade900),
                                              const SizedBox(width: 2),
                                              Text(
                                                'Locked',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.amber.shade900,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.chevron_right_rounded,
                                    size: 20,
                                    color: AppTheme.primaryColor,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _selectedRosterWeekStart =
                                          _selectedRosterWeekStart.add(
                                            const Duration(days: 7),
                                          );
                                    });
                                    _loadRosterData();
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  )
                : Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 16,
                    runSpacing: 12,
                    children: [
                      const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.date_range_rounded,
                            color: AppTheme.primaryColor,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Weekly Roster Templates',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _isPastRosterWeek ? null : _autoAllocateThisWeek,
                            icon: const Icon(Icons.auto_awesome, size: 14),
                            label: const Text(
                              'Auto-Allocate This Week',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.primaryColor,
                              side: const BorderSide(
                                color: AppTheme.borderColor,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _isPastRosterWeek ? null : _autoShuffleNextWeek,
                            icon: const Icon(Icons.shuffle_rounded, size: 14),
                            label: const Text(
                              'Auto-Shuffle Next Week',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.primaryColor,
                              side: const BorderSide(
                                color: AppTheme.borderColor,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),

                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.chevron_left_rounded,
                                    size: 20,
                                    color: AppTheme.primaryColor,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _selectedRosterWeekStart =
                                          _selectedRosterWeekStart.subtract(
                                            const Duration(days: 7),
                                          );
                                    });
                                    _loadRosterData();
                                  },
                                  tooltip: 'Previous Week',
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.05),
                                        blurRadius: 4,
                                        offset: const Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '$weekStartStr - $weekEndStr',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: AppTheme.primaryColor,
                                        ),
                                      ),
                                      if (_isPastRosterWeek) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.amber.shade100,
                                            borderRadius: BorderRadius.circular(4),
                                            border: Border.all(color: Colors.amber.shade400),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.lock_outline, size: 11, color: Colors.amber.shade900),
                                              const SizedBox(width: 2),
                                              Text(
                                                'Locked',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.amber.shade900,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.chevron_right_rounded,
                                    size: 20,
                                    color: AppTheme.primaryColor,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _selectedRosterWeekStart =
                                          _selectedRosterWeekStart.add(
                                            const Duration(days: 7),
                                          );
                                    });
                                    _loadRosterData();
                                  },
                                  tooltip: 'Next Week',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
            const Divider(height: 24),
            const Text(
              'Assign nurses to weekly slots. The backend will automatically generate the 7 daily shift allocations for this entire week.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 24),

            if (_shifts.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Text(
                    'Please define shift schedules first.',
                    style: TextStyle(color: Colors.grey.shade500),
                  ),
                ),
              )
            else ...[
              if (_rosters.isEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 20),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blue.shade200),
                  ),
                  child: isMobile
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  color: Colors.blue.shade700,
                                ),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Text(
                                    'No shifts allocated for this week.',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primaryColor,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Please allocate shifts manually or navigate to the previous week to auto-shuffle slots into this week.',
                              style: TextStyle(
                                color: AppTheme.textSecondaryColor,
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              onPressed: _isPastRosterWeek ? null : _autoAllocateThisWeek,
                              icon: const Icon(Icons.auto_awesome, size: 14),
                              label: const Text('Auto-Allocate This Week'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primaryColor,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              color: Colors.blue.shade700,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'No shifts allocated for this week.',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primaryColor,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  const Text(
                                    'Please allocate shifts manually or navigate to the previous week to auto-shuffle slots into this week.',
                                    style: TextStyle(
                                      color: AppTheme.textSecondaryColor,
                                      fontSize: 11,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  ElevatedButton.icon(
                                    onPressed: _isPastRosterWeek ? null : _autoAllocateThisWeek,
                                    icon: const Icon(
                                      Icons.auto_awesome,
                                      size: 14,
                                    ),
                                    label: const Text(
                                      'Auto-Allocate This Week',
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.primaryColor,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 8,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                ),
              if (isMobile)
                _buildMobileRosterList(WARD_TYPES)
              else
                _buildDesktopRosterGrid(WARD_TYPES),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopRosterGrid(List<String> wards) {
    return Column(
      children: [
        // Header Row
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              const Expanded(
                flex: 12,
                child: Padding(
                  padding: EdgeInsets.only(left: 16),
                  child: Text(
                    'Ward / Dept',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                ),
              ),
              ..._shifts.map((shift) {
                final shiftTheme = _getShiftTheme(shift);
                return Expanded(
                  flex: 15,
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 8,
                    ),
                    decoration: BoxDecoration(
                      color: shiftTheme['bg'] as Color,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: shiftTheme['border'] as Color,
                        width: 1,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              shiftTheme['icon'] as IconData,
                              size: 14,
                              color: shiftTheme['text'] as Color,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              shift['name'] ?? '',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: shiftTheme['text'] as Color,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '(${_formatTo12Hour(shift['start_time'])} - ${_formatTo12Hour(shift['end_time'])})',
                          style: TextStyle(
                            fontSize: 10,
                            color: (shiftTheme['text'] as Color).withOpacity(
                              0.8,
                            ),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),

        // Data Rows
        ...wards.map((ward) {
          final wardInfo = _getWardInfo(ward);
          return Container(
            height: 64,
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade100, width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.015),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                // Ward Header Cell
                Expanded(
                  flex: 12,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: wardInfo['bg'] as Color,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            wardInfo['icon'] as IconData,
                            size: 18,
                            color: wardInfo['color'] as Color,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '$ward Ward',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Shift Allocation Cells
                ..._shifts.map((shift) {
                  final roster = _getWeeklyRoster(ward, shift['id']);
                  final bool hasAssignment = roster.isNotEmpty;
                  final nurseName = roster['nurse_name'] ?? 'Unassigned';

                  return Expanded(
                    flex: 15,
                    child: Container(
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: hasAssignment
                          ? _buildAssignedNurseChip(
                              nurseName,
                              roster['id'],
                              ward: ward,
                              shift: shift,
                            )
                          : _buildAssignNurseButton(ward, shift['id']),
                    ),
                  );
                }),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildMobileRosterList(List<String> wards) {
    return Column(
      children: wards.map((ward) {
        final wardInfo = _getWardInfo(ward);
        return Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade100),
          ),
          child: ExpansionTile(
            leading: Icon(
              wardInfo['icon'] as IconData,
              color: wardInfo['color'] as Color,
            ),
            title: Text(
              '$ward Ward',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            children: _shifts.map((shift) {
              final roster = _getWeeklyRoster(ward, shift['id']);
              final bool hasAssignment = roster.isNotEmpty;
              final nurseName = roster['nurse_name'] ?? 'Unassigned';

              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      shift['name'] ?? '',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondaryColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    hasAssignment
                        ? _buildAssignedNurseChip(
                            nurseName,
                            roster['id'],
                            ward: ward,
                            shift: shift,
                          )
                        : SizedBox(
                            width: 140,
                            child: _buildAssignNurseButton(ward, shift['id']),
                          ),
                  ],
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildShiftDefinitionsCard() {
    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.schedule, color: AppTheme.primaryColor),
                    SizedBox(width: 10),
                    Text(
                      'Shift Schedules',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _showShiftDialog(null),
                    icon: const Icon(Icons.add, size: 14),
                    label: const Text(
                      'Define Shift',
                      style: TextStyle(fontSize: 12),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            if (_shifts.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Text(
                    'No shift schedules defined.',
                    style: TextStyle(color: Colors.grey.shade500),
                  ),
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _shifts.length,
                itemBuilder: (context, index) {
                  final shift = _shifts[index];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: () {
                      final sName = (shift['name'] ?? shift['shift_name'] ?? '').toString().trim().toLowerCase();
                      final sCode = (shift['code'] ?? '').toString().trim().toUpperCase();
                      final isPredefined = ['morning', 'evening', 'night'].contains(sName) ||
                          ['MOR', 'EVE', 'NIG'].contains(sCode) ||
                          shift['is_predefined'] == true;

                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        shift['name'] ?? '',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (isPredefined) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.blue.shade50,
                                          borderRadius: BorderRadius.circular(4),
                                          border: Border.all(color: Colors.blue.shade200),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.lock_outline, size: 11, color: Colors.blue.shade700),
                                            const SizedBox(width: 3),
                                            Text(
                                              'Mandatory',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.blue.shade700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Timings: ${_formatTo12Hour(shift['start_time'])} - ${_formatTo12Hour(shift['end_time'])}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondaryColor,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 16,
                                  color: AppTheme.primaryColor,
                                ),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Edit Shift',
                                onPressed: () => _showShiftDialog(shift),
                              ),
                              const SizedBox(width: 4),
                              if (isPredefined)
                                Tooltip(
                                  message: 'Predefined mandatory shift schedules (Morning, Evening, Night) cannot be deleted as they are required for regular hospital operations.',
                                  child: IconButton(
                                    icon: Icon(
                                      Icons.lock,
                                      size: 16,
                                      color: Colors.grey.shade400,
                                    ),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () {
                                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('Predefined main shift schedules (Morning, Evening, Night) cannot be deleted as they are required for regular hospital operations.'),
                                          backgroundColor: AppTheme.dangerColor,
                                          duration: Duration(seconds: 3),
                                        ),
                                      );
                                    },
                                  ),
                                )
                              else
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 16,
                                    color: Colors.redAccent,
                                  ),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Delete Shift',
                                  onPressed: () => _deleteShift(shift['id']),
                                ),
                            ],
                          ),
                        ],
                      );
                    }(),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showAllocateNurseDialog() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      _selectedAllocNurse = null;
      _selectedAllocShift = null;
      _selectedAllocWard = null;
      _selectedAllocDate = today; // default to today's date
    });

    showDialog(
      context: context,
      builder: (ctx) {
        final WARD_TYPES = ['General', 'ICU', 'Private', 'Semi-Private'];
        String? allocError;
        bool isSaving = false;
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  const Icon(
                    Icons.assignment_ind_outlined,
                    color: AppTheme.primaryColor,
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Allocate Nurse (Daily)',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: SizedBox(
                  width: 400,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (allocError != null) ...[
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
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
                                  allocError!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: AppTheme.dangerColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const Divider(height: 16),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.info_outline, size: 16, color: AppTheme.primaryColor),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Shift allocation is for IPD only.',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Dropdown Nurse
                      const Text(
                        'Nurse',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      CustomDropdownSearch(
                        label: '',
                        hint: 'Select Nurse',
                        value:
                            _selectedAllocNurse == null ||
                                !_nurses.any(
                                  (n) => n.id == _selectedAllocNurse!.id,
                                )
                            ? null
                            : _selectedAllocNurse!.id.toString(),
                        dropdownMap: {
                          for (var n in _nurses)
                            n.id.toString():
                                n.staffUniqueId != null &&
                                    n.staffUniqueId!.isNotEmpty
                                ? '${n.fullname} (${n.staffUniqueId})'
                                : n.fullname,
                        },
                        onChanged: (val) {
                          final found = val == null
                              ? null
                              : _nurses.firstWhere(
                                  (n) => n.id.toString() == val,
                                );
                          setDialogState(() => _selectedAllocNurse = found);
                          setState(() => _selectedAllocNurse = found);
                        },
                      ),
                      const SizedBox(height: 16),

                      // Dropdown Shift
                      const Text(
                        'Shift Schedule',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      CustomDropdownSearch(
                        label: '',
                        hint: 'Select Shift',
                        value:
                            _selectedAllocShift == null ||
                                !_shifts.any(
                                  (s) => s['id'] == _selectedAllocShift!['id'] &&
                                      s['is_active'] != false &&
                                      (s['status'] == null || s['status'].toString().toLowerCase() == 'active'),
                                )
                            ? null
                            : _selectedAllocShift!['id'].toString(),
                        dropdownMap: {
                          for (var s in _shifts.where((s) =>
                              s['is_active'] != false &&
                              (s['status'] == null || s['status'].toString().toLowerCase() == 'active')))
                            s['id'].toString():
                                '${s['name']} (${_formatTo12Hour(s['start_time'])} - ${_formatTo12Hour(s['end_time'])})',
                        },
                        onChanged: (val) {
                          final found = val == null
                              ? null
                              : _shifts.firstWhere(
                                  (s) => s['id'].toString() == val,
                                );
                          setDialogState(() => _selectedAllocShift = found);
                          setState(() => _selectedAllocShift = found);
                        },
                      ),
                      const SizedBox(height: 16),

                      // Dropdown Ward
                      const Text(
                        'Ward / Department',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      CustomDropdownSearch(
                        label: '',
                        hint: 'Select Ward',
                        value: _selectedAllocWard,
                        dropdownMap: {for (var w in WARD_TYPES) w: '$w Ward'},
                        onChanged: (val) {
                          setDialogState(() => _selectedAllocWard = val);
                          setState(() => _selectedAllocWard = val);
                        },
                      ),
                      const SizedBox(height: 16),

                      // Date Picker
                      const Text(
                        'Allocation Date',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () async {
                          final now = DateTime.now();
                          final today = DateTime(now.year, now.month, now.day);
                          final initial = _selectedAllocDate != null &&
                                  !_selectedAllocDate!.isBefore(today)
                              ? _selectedAllocDate!
                              : today;

                          final picked = await showDatePicker(
                            context: dialogCtx,
                            initialDate: initial,
                            firstDate: today,
                            lastDate: DateTime.now().add(
                              const Duration(days: 365),
                            ),
                            initialEntryMode: DatePickerEntryMode.calendarOnly,
                            selectableDayPredicate: (day) {
                              final d = DateTime(day.year, day.month, day.day);
                              return !d.isBefore(today);
                            },
                            builder: (context, child) {
                              return Theme(
                                data: Theme.of(context).copyWith(
                                  colorScheme: const ColorScheme.light(
                                    primary: AppTheme.primaryColor,
                                    onPrimary: Colors.white,
                                    onSurface: AppTheme.textPrimaryColor,
                                  ),
                                ),
                                child: child!,
                              );
                            },
                          );
                          if (picked != null) {
                            if (picked.isBefore(today)) {
                              setDialogState(() {
                                allocError = 'Allocation date cannot be in the past.';
                              });
                            } else {
                              setDialogState(() {
                                _selectedAllocDate = picked;
                                allocError = null;
                              });
                              setState(() => _selectedAllocDate = picked);
                            }
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.grey.shade400),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _selectedAllocDate != null
                                    ? DateFormat(
                                        'dd-MM-yyyy',
                                      ).format(_selectedAllocDate!)
                                    : 'Choose Date',
                              ),
                              const Icon(
                                Icons.calendar_today,
                                size: 18,
                                color: Colors.grey,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF4A5568),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 18,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    minimumSize: const Size(130, 48),
                  ),
                  onPressed: () {
                    ModalHistoryHelper.skipNextHistoryBack();
                    Navigator.pop(dialogCtx);
                  },
                  child: const Text(
                    'Cancel',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.logoRed,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 18,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    minimumSize: const Size(130, 48),
                    elevation: 0,
                  ),
                  onPressed: isSaving
                      ? null
                      : () async {
                          final now = DateTime.now();
                          final today = DateTime(now.year, now.month, now.day);

                          if (_selectedAllocNurse == null ||
                              _selectedAllocShift == null ||
                              _selectedAllocWard == null ||
                              _selectedAllocDate == null) {
                            setDialogState(() {
                              allocError =
                                  'Please select Nurse, Shift, Ward, and Date.';
                            });
                            return;
                          }

                          final allocDay = DateTime(
                            _selectedAllocDate!.year,
                            _selectedAllocDate!.month,
                            _selectedAllocDate!.day,
                          );
                          if (allocDay.isBefore(today)) {
                            setDialogState(() {
                              allocError =
                                  'Allocation date cannot be in the past.';
                            });
                            return;
                          }

                          setDialogState(() {
                            isSaving = true;
                            allocError = null;
                          });

                          final dateStr = DateFormat('yyyy-MM-dd')
                              .format(_selectedAllocDate!);

                          try {
                            await _shiftCtrl.createAllocation(
                              _selectedAllocNurse!.id,
                              _selectedAllocShift!['id'],
                              _selectedAllocWard!,
                              dateStr,
                            );
                            if (mounted) {
                              ModalHistoryHelper.skipNextHistoryBack();
                              Navigator.pop(dialogCtx);
                              setState(() {
                                _selectedAllocNurse = null;
                                _selectedAllocShift = null;
                                _selectedAllocWard = null;
                                _selectedAllocDate = null;
                              });
                              // Partial async update of allocations without full page reload
                              _shiftCtrl.fetchAllocations().then((allocs) {
                                if (mounted) {
                                  setState(() => _allocations =
                                      List<Map<String, dynamic>>.from(allocs));
                                }
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content:
                                      Text('Nurse allocated successfully!'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            }
                          } catch (e) {
                            final cleanMsg = e
                                .toString()
                                .replaceAll('Exception: ', '')
                                .replaceAll('Error: ', '')
                                .trim();
                            setDialogState(() {
                              isSaving = false;
                              allocError = cleanMsg.isNotEmpty
                                  ? cleanMsg
                                  : 'Failed to allocate nurse. Please check for scheduling conflicts.';
                            });
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Save Allocation',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildAllocationLogsCard() {
    final bool isMobile = MediaQuery.of(context).size.width < 900;

    // Collect unique nurse names for filter dropdown
    final Set<String> nurseNameSet = {};
    for (final a in _allocations) {
      final name = a['nurse_name']?.toString().trim();
      if (name != null && name.isNotEmpty) {
        nurseNameSet.add(name);
      }
    }
    for (final n in _nurses) {
      if (n.fullname.trim().isNotEmpty) {
        nurseNameSet.add(n.fullname.trim());
      }
    }
    final List<String> uniqueNurseNames = nurseNameSet.toList()..sort();

    final filteredList = _filteredAllocations;

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.history,
                  color: AppTheme.primaryColor,
                  size: isMobile ? 20 : 24,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Allocation Logs & Schedule History',
                    style: TextStyle(
                      fontSize: isMobile ? 15 : 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: () => setState(() => _allocLogViewMode = 'table'),
                        borderRadius: BorderRadius.circular(7),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: _allocLogViewMode == 'table' ? AppTheme.primaryColor : Colors.transparent,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.table_chart_outlined,
                                size: 14,
                                color: _allocLogViewMode == 'table' ? Colors.white : AppTheme.textSecondaryColor,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Table View',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: _allocLogViewMode == 'table' ? Colors.white : AppTheme.textSecondaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => setState(() => _allocLogViewMode = 'timetable'),
                        borderRadius: BorderRadius.circular(7),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: _allocLogViewMode == 'timetable' ? AppTheme.primaryColor : Colors.transparent,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.calendar_view_week,
                                size: 14,
                                color: _allocLogViewMode == 'timetable' ? Colors.white : AppTheme.textSecondaryColor,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Weekly Timetable',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: _allocLogViewMode == 'timetable' ? Colors.white : AppTheme.textSecondaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isMobile && _allocations.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${filteredList.length} of ${_allocations.length} records',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const Divider(height: 24),

            // --- History Filter Controls (by Nurse, Date Range, or Week) ---
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // 1. Instant Text Search
                SizedBox(
                  width: isMobile ? double.infinity : 200,
                  height: 40,
                  child: TextField(
                    controller: _allocLogSearchCtrl,
                    decoration: InputDecoration(
                      hintText: 'Search nurse, ward...',
                      hintStyle: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                      prefixIcon: const Icon(Icons.search, size: 16, color: AppTheme.textSecondaryColor),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                      filled: true,
                      fillColor: const Color(0xFFF1F5F9),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (val) {
                      setState(() {
                        _allocLogSearchQuery = val;
                      });
                    },
                  ),
                ),

                // 2. Nurse Filter Dropdown
                Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: _allocLogNurseFilter != 'All'
                        ? AppTheme.primaryColor.withOpacity(0.06)
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _allocLogNurseFilter != 'All'
                          ? AppTheme.primaryColor
                          : Colors.grey.shade300,
                    ),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _allocLogNurseFilter,
                      icon: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: AppTheme.textSecondaryColor,
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _allocLogNurseFilter != 'All'
                            ? AppTheme.primaryColor
                            : AppTheme.textPrimaryColor,
                      ),
                      dropdownColor: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _allocLogNurseFilter = val);
                        }
                      },
                      items: [
                        const DropdownMenuItem(value: 'All', child: Text('All Nurses')),
                        ...uniqueNurseNames.map(
                          (name) => DropdownMenuItem(value: name, child: Text(name)),
                        ),
                      ],
                    ),
                  ),
                ),

                // 3. Date / Date Range Picker
                InkWell(
                  onTap: () async {
                    final picked = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                      initialDateRange: _allocLogDateRangeFilter,
                      builder: (context, child) {
                        return Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: 440,
                              maxHeight: 560,
                            ),
                            child: Container(
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 20,
                                    offset: Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Theme(
                                data: Theme.of(context).copyWith(
                                  colorScheme: const ColorScheme.light(
                                    primary: AppTheme.primaryColor,
                                    onPrimary: Colors.white,
                                    onSurface: AppTheme.textPrimaryColor,
                                  ),
                                ),
                                child: child!,
                              ),
                            ),
                          ),
                        );
                      },
                    );
                    if (picked != null) {
                      setState(() {
                        _allocLogDateRangeFilter = picked;
                        _allocLogWeekFilter = null;
                        _allocLogWeekPreset = 'All';
                      });
                    }
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: _allocLogDateRangeFilter != null
                          ? AppTheme.primaryColor.withOpacity(0.06)
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _allocLogDateRangeFilter != null
                            ? AppTheme.primaryColor
                            : Colors.grey.shade300,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.date_range_rounded,
                          size: 15,
                          color: _allocLogDateRangeFilter != null
                              ? AppTheme.primaryColor
                              : AppTheme.textSecondaryColor,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _allocLogDateRangeFilter != null
                              ? '${DateFormat('dd MMM').format(_allocLogDateRangeFilter!.start)} - ${DateFormat('dd MMM').format(_allocLogDateRangeFilter!.end)}'
                              : 'Filter by Date',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _allocLogDateRangeFilter != null
                                ? AppTheme.primaryColor
                                : AppTheme.textSecondaryColor,
                          ),
                        ),
                        if (_allocLogDateRangeFilter != null) ...[
                          const SizedBox(width: 4),
                          GestureDetector(
                            onTap: () {
                              setState(() => _allocLogDateRangeFilter = null);
                            },
                            child: const Icon(Icons.close, size: 14, color: AppTheme.primaryColor),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // 4. Week Filter Preset Dropdown
                Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: _allocLogWeekPreset != 'All'
                        ? AppTheme.primaryColor.withOpacity(0.06)
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _allocLogWeekPreset != 'All'
                          ? AppTheme.primaryColor
                          : Colors.grey.shade300,
                    ),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _allocLogWeekPreset,
                      icon: const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: AppTheme.textSecondaryColor,
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _allocLogWeekPreset != 'All'
                            ? AppTheme.primaryColor
                            : AppTheme.textPrimaryColor,
                      ),
                      dropdownColor: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      onChanged: (val) {
                        if (val != null) {
                          _applyWeekPreset(val);
                        }
                      },
                      items: const [
                        DropdownMenuItem(value: 'All', child: Text('All Weeks')),
                        DropdownMenuItem(value: 'This Week', child: Text('This Week')),
                        DropdownMenuItem(value: 'Last Week', child: Text('Last Week')),
                        DropdownMenuItem(value: 'Next Week', child: Text('Next Week')),
                      ],
                    ),
                  ),
                ),

                // 5. Clear Filters Button
                if (_hasActiveAllocLogFilters)
                  TextButton.icon(
                    onPressed: _resetAllocLogFilters,
                    icon: const Icon(
                      Icons.filter_alt_off_rounded,
                      size: 14,
                      color: AppTheme.dangerColor,
                    ),
                    label: const Text(
                      'Clear Filters',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.dangerColor,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),

            if (_allocLogViewMode == 'timetable')
              _buildWeeklyTimetableView(filteredList)
            else if (filteredList.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.filter_list_off, size: 36, color: Colors.grey.shade400),
                      const SizedBox(height: 10),
                      Text(
                        _allocations.isEmpty
                            ? 'No shift allocations logged.'
                            : 'No allocation logs match the selected filter criteria.',
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                      ),
                      if (_hasActiveAllocLogFilters) ...[
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: _resetAllocLogFilters,
                          child: const Text('Reset Filters'),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            else
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.borderColor.withOpacity(0.5),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      return Scrollbar(
                        controller: _shiftAllocHorizontalScrollController,
                        thumbVisibility: true,
                        child: SingleChildScrollView(
                          controller: _shiftAllocHorizontalScrollController,
                          scrollDirection: Axis.horizontal,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minWidth: constraints.maxWidth,
                            ),
                            child: DataTable(
                              horizontalMargin: 20,
                              columnSpacing: 24,
                              headingRowHeight: 52,
                              dataRowMinHeight: 58,
                              dataRowMaxHeight: 72,
                              headingRowColor: WidgetStateProperty.resolveWith(
                                (states) => AppTheme.getTableHeadingRowColor(context),
                              ),
                              headingTextStyle: AppTheme.tableHeadingTextStyle(context),
                              columns: [
                                AppTheme.dataColumnHeader(context: context, label: 'Date', icon: Icons.calendar_today_outlined),
                                AppTheme.dataColumnHeader(context: context, label: 'Nurse', icon: Icons.person_outline),
                                AppTheme.dataColumnHeader(context: context, label: 'Ward', icon: Icons.meeting_room_outlined),
                                AppTheme.dataColumnHeader(context: context, label: 'Shift', icon: Icons.schedule_outlined),
                                AppTheme.dataColumnHeader(context: context, label: 'Timings', icon: Icons.access_time),
                                AppTheme.dataColumnHeader(context: context, label: 'Status', icon: Icons.verified_outlined),
                                AppTheme.dataColumnHeader(context: context, label: 'Actions', icon: Icons.settings_outlined),
                              ],
                              rows: filteredList.map((alloc) {
                                final dateStr = alloc['allocation_date'] != null
                                    ? DateFormat('dd-MM-yyyy').format(
                                        DateTime.parse(
                                          alloc['allocation_date'],
                                        ),
                                      )
                                    : '--';
                                final timings =
                                    '${_formatTo12Hour(alloc['start_time'])} - ${_formatTo12Hour(alloc['end_time'])}';
                                final status = alloc['status'] ?? 'Active';
                                final statusColor = status == 'Active'
                                    ? Colors.green
                                    : Colors.grey;

                                return DataRow(
                                  cells: [
                                    DataCell(
                                      Text(
                                        dateStr,
                                        style: const TextStyle(fontWeight: FontWeight.w500),
                                      ),
                                    ),
                                    DataCell(
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          CircleAvatar(
                                            radius: 12,
                                            backgroundColor: AppTheme.primaryColor.withOpacity(0.12),
                                            child: Text(
                                              (alloc['nurse_name']?.toString().trim().isNotEmpty == true)
                                                  ? alloc['nurse_name'].toString().trim().substring(0, 1).toUpperCase()
                                                  : 'N',
                                              style: const TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                color: AppTheme.primaryColor,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            alloc['nurse_name'] ?? 'Unknown',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    DataCell(
                                      Text('${alloc['ward_type'] ?? ''} Ward'),
                                    ),
                                    DataCell(
                                      Builder(
                                        builder: (context) {
                                          final sName = (alloc['shift_name'] ?? '').toString();
                                          final sLower = sName.toLowerCase();
                                          final Color shiftColor = sLower.contains('morn')
                                              ? Colors.orange.shade800
                                              : sLower.contains('even')
                                                  ? Colors.indigo.shade700
                                                  : sLower.contains('night')
                                                      ? Colors.blueGrey.shade800
                                                      : AppTheme.primaryColor;
                                          final IconData shiftIcon = sLower.contains('morn')
                                              ? Icons.wb_sunny_outlined
                                              : sLower.contains('even')
                                                  ? Icons.nights_stay_outlined
                                                  : sLower.contains('night')
                                                      ? Icons.bedtime_outlined
                                                      : Icons.schedule_outlined;
                                          return Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: shiftColor.withOpacity(0.08),
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(color: shiftColor.withOpacity(0.25)),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(shiftIcon, size: 12, color: shiftColor),
                                                const SizedBox(width: 4),
                                                Text(
                                                  sName,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                    color: shiftColor,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    DataCell(Text(timings)),
                                    DataCell(
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: statusColor.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                        child: Text(
                                          status,
                                          style: TextStyle(
                                            color: statusColor,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            icon: const Icon(
                                              Icons.swap_horiz_rounded,
                                              color: AppTheme.primaryColor,
                                              size: 19,
                                            ),
                                            tooltip:
                                                'Substitute Nurse (Leave Replacement)',
                                            onPressed: () =>
                                                _showSubstituteNurseDialog(
                                                    alloc),
                                          ),
                                          IconButton(
                                            icon: const Icon(
                                              Icons.delete_outline,
                                              color: Colors.redAccent,
                                              size: 18,
                                            ),
                                            tooltip:
                                                'Remove Single-Day Allocation',
                                            onPressed: () =>
                                                _deleteAllocation(alloc['id']),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeeklyTimetableView(List<Map<String, dynamic>> filteredList) {
    final daysOfWeek = List.generate(7, (i) => _timetableCurrentWeekMonday.add(Duration(days: i)));
    final weekStartStr = DateFormat('dd MMM').format(daysOfWeek.first);
    final weekEndStr = DateFormat('dd MMM yyyy').format(daysOfWeek.last);

    // Collect nurses for the timetable rows
    final Set<String> nurseNames = {};
    for (final a in filteredList) {
      final name = a['nurse_name']?.toString().trim();
      if (name != null && name.isNotEmpty) nurseNames.add(name);
    }
    for (final n in _nurses) {
      if (_allocLogNurseFilter == 'All' || _allocLogNurseFilter == n.fullname.trim()) {
        if (_allocLogSearchQuery.isEmpty || n.fullname.toLowerCase().contains(_allocLogSearchQuery.toLowerCase())) {
          nurseNames.add(n.fullname.trim());
        }
      }
    }
    final sortedNurses = nurseNames.toList()..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Week Navigation Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _timetableCurrentWeekMonday = _timetableCurrentWeekMonday.subtract(const Duration(days: 7));
                      });
                    },
                    icon: const Icon(Icons.chevron_left, size: 18),
                    label: const Text('Previous Week'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: () {
                      final now = DateTime.now();
                      setState(() {
                        _timetableCurrentWeekMonday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
                      });
                    },
                    icon: const Icon(Icons.today, size: 16),
                    label: const Text('This Week'),
                    style: TextButton.styleFrom(
                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _timetableCurrentWeekMonday = _timetableCurrentWeekMonday.add(const Duration(days: 7));
                      });
                    },
                    icon: const Icon(Icons.chevron_right, size: 18),
                    label: const Text('Next Week'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  const Icon(Icons.calendar_month, size: 16, color: AppTheme.primaryColor),
                  const SizedBox(width: 6),
                  Text(
                    '$weekStartStr – $weekEndStr',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.primaryColor),
                  ),
                ],
              ),
            ],
          ),
        ),

        // School Timetable Grid
        if (sortedNurses.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                'No nurses or shift records found for this week.',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  horizontalMargin: 12,
                  columnSpacing: 8,
                  headingRowHeight: 48,
                  dataRowMinHeight: 70,
                  dataRowMaxHeight: 100,
                  headingRowColor: WidgetStateProperty.all(const Color(0xFFF1F5F9)),
                  columns: [
                    const DataColumn(
                      label: SizedBox(
                        width: 150,
                        child: Text(
                          'Nurse Staff',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF334155)),
                        ),
                      ),
                    ),
                    ...daysOfWeek.map((day) {
                      final dayName = DateFormat('EEE').format(day);
                      final dayNum = DateFormat('dd/MM').format(day);
                      final isToday = day.year == DateTime.now().year && day.month == DateTime.now().month && day.day == DateTime.now().day;
                      return DataColumn(
                        label: SizedBox(
                          width: 130,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                dayName.toUpperCase(),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                  color: isToday ? AppTheme.primaryColor : const Color(0xFF475569),
                                ),
                              ),
                              Text(
                                dayNum,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: isToday ? AppTheme.primaryColor : const Color(0xFF64748B),
                                  fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ],
                  rows: sortedNurses.map((nurseName) {
                    return DataRow(
                      cells: [
                        DataCell(
                          SizedBox(
                            width: 150,
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 14,
                                  backgroundColor: AppTheme.primaryColor.withOpacity(0.12),
                                  child: Text(
                                    nurseName.isNotEmpty ? nurseName[0].toUpperCase() : 'N',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: AppTheme.primaryColor),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    nurseName,
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        ...daysOfWeek.map((day) {
                          final dayIso = DateFormat('yyyy-MM-dd').format(day);
                          // Find allocations for this nurse on this day
                          final allocsForDay = _allocations.where((a) {
                            final aName = a['nurse_name']?.toString().trim();
                            if (aName != nurseName) return false;
                            final aDate = a['allocation_date']?.toString();
                            if (aDate == null) return false;
                            return aDate.startsWith(dayIso);
                          }).toList();

                          if (allocsForDay.isEmpty) {
                            return DataCell(
                              SizedBox(
                                width: 130,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: const Color(0xFFE2E8F0)),
                                  ),
                                  child: const Text(
                                    'Off / Free',
                                    style: TextStyle(fontSize: 10, color: Color(0xFF94A3B8), fontStyle: FontStyle.italic),
                                  ),
                                ),
                              ),
                            );
                          }

                          final alloc = allocsForDay.first;
                          final shiftName = alloc['shift_name'] ?? 'Duty';
                          final wardName = alloc['ward_name'] ?? 'Ward';
                          final startTime = alloc['start_time'] ?? '';
                          final endTime = alloc['end_time'] ?? '';
                          final timeStr = startTime.isNotEmpty && endTime.isNotEmpty
                              ? '${_formatTo12Hour(startTime)} - ${_formatTo12Hour(endTime)}'
                              : '';

                          final sLower = shiftName.toString().toLowerCase();
                          Color badgeBg = const Color(0xFFEFF6FF);
                          Color badgeText = const Color(0xFF1D4ED8);
                          if (sLower.contains('morning')) {
                            badgeBg = const Color(0xFFFEF3C7);
                            badgeText = const Color(0xFFB45309);
                          } else if (sLower.contains('evening')) {
                            badgeBg = const Color(0xFFF3E8FF);
                            badgeText = const Color(0xFF7E22CE);
                          } else if (sLower.contains('night')) {
                            badgeBg = const Color(0xFFE0E7FF);
                            badgeText = const Color(0xFF3730A3);
                          }

                          return DataCell(
                            SizedBox(
                              width: 130,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: badgeBg,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: badgeText.withOpacity(0.3)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            shiftName,
                                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: badgeText),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      wardName,
                                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 10, color: Colors.grey.shade800),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (timeStr.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        timeStr,
                                        style: TextStyle(fontSize: 9, color: Colors.grey.shade600),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
      ],
    );
  }

  // --- Home Visit Care Section (Admin Only Schedule) ---

  Widget _buildAdminHomeVisitCare(bool isMobile) {
    final langProvider = Provider.of<LanguageProvider>(context);
    if (_selectedHomeVisitId != null) {
      return Localizations.override(
        context: context,
        locale: langProvider.locale,
        child: HomeVisitExecutionScreen(
          key: ValueKey('admin_home_visit_${_selectedHomeVisitId}'),
          visitId: _selectedHomeVisitId!,
          isReadOnlyView: true,
          onBack: () {
            setState(() {
              _selectedHomeVisitId = null;
            });
            context.go(AppRoutes.adminHomeVisits);
          },
        ),
      );
    }

    return Localizations.override(
      context: context,
      locale: langProvider.locale,
      child: Consumer<LanguageProvider>(
        builder: (context, langProvider, child) {
          return Container(
            color: AppTheme.backgroundColor,
          child: Column(
            children: [
              Container(
                padding: EdgeInsets.fromLTRB(
                  isMobile ? 16 : 24,
                  isMobile ? 16 : 20,
                  isMobile ? 16 : 24,
                  12,
                ),
                child: isMobile
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.home_work_outlined,
                                color: AppTheme.primaryColor,
                                size: 24,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      context.tr(
                                        'home_visit_care_scheduling',
                                        fallback: 'Home Visit Care & Scheduling',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.textPrimaryColor,
                                        fontFamily: 'Inter',
                                      ),
                                    ),
                                    Text(
                                      context.tr(
                                        'home_visit_care_scheduling_sub',
                                        fallback:
                                            'Schedule home care visits by assigning nurses & patients',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                        fontFamily: 'Inter',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            height: 44,
                            child: ElevatedButton.icon(
                              style: AppTheme.dangerButton,
                              icon: const Icon(
                                Icons.add,
                                color: Colors.white,
                                size: 18,
                              ),
                              label: Text(
                                context.tr(
                                  'schedule_home_visit',
                                  fallback: 'Schedule Home Visit',
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: Colors.white,
                                ),
                              ),
                              onPressed: () =>
                                  _showAdminScheduleVisitDialog(context),
                            ),
                          ),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.home_work_outlined,
                                  color: AppTheme.primaryColor,
                                  size: 28,
                                ),
                                const SizedBox(width: 14),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        context.tr(
                                          'home_visit_care_scheduling',
                                          fallback: 'Home Visit Care & Scheduling',
                                        ),
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: AppTheme.textPrimaryColor,
                                          fontFamily: 'Inter',
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        context.tr(
                                          'home_visit_care_scheduling_sub',
                                          fallback:
                                              'Schedule home care visits by assigning nurses & patients',
                                        ),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey,
                                          fontFamily: 'Inter',
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            height: 42,
                            child: ElevatedButton.icon(
                              style: AppTheme.dangerButton,
                              icon: const Icon(
                                Icons.add,
                                color: Colors.white,
                                size: 18,
                              ),
                              label: Text(
                                context.tr(
                                  'schedule_home_visit',
                                  fallback: 'Schedule Home Visit',
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: Colors.white,
                                ),
                              ),
                              onPressed: () =>
                                  _showAdminScheduleVisitDialog(context),
                            ),
                          ),
                        ],
                      ),
              ),
              Expanded(
                child: HomeVisitListView(
                  showHeader: false,
                  showScheduleButton: false,
                  showExecuteButton: false,
                  onViewSummary: (visitId) {
                    setState(() {
                      _selectedHomeVisitId = visitId;
                    });
                    context.go('/admin/home-visits/summary/$visitId');
                  },
                ),
              ),
            ],
          ),
        );
        },
      ),
    );
  }


  void _showAdminScheduleVisitDialog(BuildContext context) async {
    List<UserModel> availableNurses = _nurses;
    if (availableNurses.isEmpty) {
      try {
        availableNurses = await _adminController.fetchStaff(role: 'Nurse');
      } catch (_) {}
    }

    List<PatientModel> availablePatients = _dbPatients;
    if (availablePatients.isEmpty) {
      try {
        availablePatients = await _patientController.fetchPatients();
      } catch (_) {}
    }

    UserModel? selectedNurse;
    PatientModel? selectedPatient;

    final now = DateTime.now();
    final dateCtrl = TextEditingController(
      text:
          "${now.day.toString().padLeft(2, '0')}-${now.month.toString().padLeft(2, '0')}-${now.year}",
    );
    final addressCtrl = TextEditingController(text: '');
    final timeCtrl = TextEditingController(text: '09:00 AM');
    bool isSubmitting = false;

    String selectedShiftKey = 'morning';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => Consumer<LanguageProvider>(
        builder: (consumerCtx, langProvider, child) => Localizations.override(
          context: dialogCtx,
          locale: langProvider.locale,
          child: StatefulBuilder(
            builder: (context, setDialogState) {
              final bool isTamil = langProvider.isTamil;
            final homeVisitCtrl = Provider.of<HomeVisitController>(
              context,
              listen: false,
            );

            String apiDateStr = dateCtrl.text;
            final dateParts = dateCtrl.text.split('-');
            if (dateParts.length == 3 && dateParts[2].length == 4) {
              apiDateStr = "${dateParts[2]}-${dateParts[1]}-${dateParts[0]}";
            }

            final String targetTime = timeCtrl.text.trim();

            // Validation Check: duplicate nurse or patient on same date and same shift/time
            final bool isDuplicateNursePatient =
                selectedNurse != null &&
                selectedPatient != null &&
                homeVisitCtrl.visits.any(
                  (v) =>
                      v.nurseId == selectedNurse!.id &&
                      v.patientId == selectedPatient!.id &&
                      v.scheduledDate == apiDateStr &&
                      (v.scheduledTime ?? '09:00 AM').trim().toLowerCase() == targetTime.toLowerCase() &&
                      v.status != 'Cancelled',
                );

            final bool isDuplicatePatientDate =
                selectedPatient != null &&
                homeVisitCtrl.visits.any(
                  (v) =>
                      v.patientId == selectedPatient!.id &&
                      v.scheduledDate == apiDateStr &&
                      (v.scheduledTime ?? '09:00 AM').trim().toLowerCase() == targetTime.toLowerCase() &&
                      v.status != 'Cancelled',
                );

            final bool hasValidationError =
                isDuplicateNursePatient || isDuplicatePatientDate;

            final Map<String, String> shiftLabels = {
              'morning': context.tr(
                'shift_morning',
                fallback: 'Morning Shift (09:00 AM - 06:00 PM)',
              ),
              'night': context.tr(
                'shift_night',
                fallback: 'Night Shift (06:00 PM - 09:00 AM)',
              ),
              'custom': context.tr('shift_custom', fallback: 'Custom Time'),
            };

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  const Icon(
                    Icons.home_work_outlined,
                    color: AppTheme.primaryColor,
                    size: 26,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.tr('schedule_home_visit', fallback: 'Schedule Home Visit'),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () {
                      FocusScope.of(context).unfocus();
                      final auth = Provider.of<AuthProvider>(context, listen: false);
                      langProvider.toggleLanguage(userId: auth.user?.id);
                    },
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppTheme.primaryColor.withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.translate,
                            size: 15,
                            color: AppTheme.primaryColor,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isTamil ? 'தமிழ்' : 'English',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20, color: Colors.grey),
                    onPressed: isSubmitting ? null : () => Navigator.of(dialogCtx).pop(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    splashRadius: 18,
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: SizedBox(
                  width: MediaQuery.of(context).size.width > 520
                      ? 480
                      : MediaQuery.of(context).size.width * 0.88,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr(
                          'schedule_home_visit_desc',
                          fallback: 'Assign a nurse and select a patient to schedule a home care visit.',
                        ),
                        style: const TextStyle(fontSize: 13, color: Colors.grey),
                      ),
                      const SizedBox(height: 16),

                      // 1. Choose Nurse
                      Text(
                        context.tr('select_nurse', fallback: 'Select Nurse:'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      CustomDropdownSearch(
                        label: '',
                        hint: context.tr('select_nurse_hint', fallback: 'Select Nurse'),
                        dropdownMap: {
                          for (final n in availableNurses)
                            n.id.toString():
                                '${TamilTransliterationHelper.formatName(n.fullname, isTamil: isTamil, showBoth: true)}${(n.staffUniqueId != null && n.staffUniqueId!.isNotEmpty) ? ' (${n.staffUniqueId})' : ''}',
                        },
                        value: selectedNurse?.id?.toString(),
                        onChanged: (val) {
                          if (val != null) {
                            final found = availableNurses.firstWhere(
                              (n) => n.id?.toString() == val,
                              orElse: () => availableNurses.first,
                            );
                            setDialogState(() {
                              selectedNurse = found;
                            });
                          } else {
                            setDialogState(() {
                              selectedNurse = null;
                            });
                          }
                        },
                        height: 48,
                        borderColor: const Color(0xFFE2E8F0),
                        focusedBorderColor: AppTheme.primaryColor,
                        fillColor: AppTheme.backgroundColor,
                        popupBgColor: Colors.white,
                      ),
                      const SizedBox(height: 16),

                      // 2. Choose Patient
                      Text(
                        context.tr('select_patient_label', fallback: 'Select Patient:'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      CustomDropdownSearch(
                        label: '',
                        hint: context.tr('search_select_patient', fallback: 'Search/Select Patient'),
                        dropdownMap: {
                          for (final p in availablePatients)
                            p.id.toString():
                                "${TamilTransliterationHelper.formatName(p.name, isTamil: isTamil, showBoth: true)} (${(p.patientId != null && p.patientId!.isNotEmpty) ? p.patientId! : 'ID: ${p.id}'})",
                        },
                        value: selectedPatient?.id?.toString(),
                        onChanged: (val) {
                          if (val != null) {
                            final pId = int.tryParse(val);
                            final found = availablePatients.firstWhere(
                              (p) => p.id == pId,
                              orElse: () => availablePatients.first,
                            );
                            setDialogState(() {
                              selectedPatient = found;
                              addressCtrl.text = found.fullAddress.isNotEmpty
                                  ? found.fullAddress
                                  : found.address;
                            });
                          } else {
                            setDialogState(() {
                              selectedPatient = null;
                              addressCtrl.text = '';
                            });
                          }
                        },
                        height: 48,
                        borderColor: const Color(0xFFE2E8F0),
                        focusedBorderColor: AppTheme.primaryColor,
                        fillColor: AppTheme.backgroundColor,
                        popupBgColor: Colors.white,
                      ),
                      const SizedBox(height: 6),
                      // Single small gray line for Visit Address directly below patient field
                      Padding(
                        padding: const EdgeInsets.only(left: 2.0),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              color: Colors.grey,
                              size: 14,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                selectedPatient != null
                                    ? '${context.tr('visit_address_label', fallback: 'Visit Address:')} ${addressCtrl.text.isNotEmpty ? addressCtrl.text : context.tr('no_address_recorded', fallback: "No address recorded")}'
                                    : '${context.tr('visit_address_label', fallback: 'Visit Address:')} ${context.tr('select_patient_to_view_address', fallback: 'Select a patient to view address')}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 3. Scheduled Date
                      Text(
                        context.tr('scheduled_date', fallback: 'Scheduled Date:'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: dateCtrl,
                        readOnly: true,
                        decoration: AppTheme.standardInputDecoration(
                          suffixIcon: const Icon(
                            Icons.calendar_today,
                            size: 18,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                        onTap: () async {
                          final DateTime? picked = await showDatePicker(
                            context: context,
                            initialDate: DateTime.now(),
                            firstDate: DateTime.now(),
                            lastDate: DateTime(2030),
                          );
                          if (picked != null) {
                            setDialogState(() {
                              dateCtrl.text =
                                  "${picked.day.toString().padLeft(2, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.year}";
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 16),

                      // 4. Shift & Scheduled Time
                      Text(
                        context.tr('shift_scheduled_time', fallback: 'Shift & Scheduled Time:'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      CustomDropdownSearch(
                        label: '',
                        hint: context.tr('select_shift_time_hint', fallback: 'Select Shift / Time'),
                        dropdownMap: shiftLabels,
                        value: selectedShiftKey,
                        onChanged: (val) async {
                          if (val == null) return;
                          setDialogState(() => selectedShiftKey = val);
                          if (val == 'custom') {
                            final TimeOfDay? customPicked = await showTimePicker(
                              context: context,
                              initialTime: const TimeOfDay(hour: 9, minute: 0),
                              helpText: context.tr('select_custom_scheduled_time', fallback: 'Select Custom Scheduled Time'),
                            );
                            if (customPicked != null) {
                              final dt = DateTime(2026, 1, 1, customPicked.hour, customPicked.minute);
                              setDialogState(() {
                                timeCtrl.text = DateFormat('hh:mm a').format(dt);
                              });
                            }
                          } else if (val == 'morning') {
                            setDialogState(() {
                              timeCtrl.text = '09:00 AM';
                            });
                          } else if (val == 'night') {
                            setDialogState(() {
                              timeCtrl.text = '06:00 PM';
                            });
                          }
                        },
                        height: 48,
                        borderColor: const Color(0xFFE2E8F0),
                        focusedBorderColor: AppTheme.primaryColor,
                        fillColor: AppTheme.backgroundColor,
                        popupBgColor: Colors.white,
                      ),

                      // Validation Warning Box
                      if (isDuplicateNursePatient) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                color: Colors.red,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '⚠️ ' +
                                      context.tr(
                                        'nurse_already_scheduled_warning',
                                        params: {
                                          'nurse': TamilTransliterationHelper.formatName(
                                            selectedNurse?.fullname ?? '',
                                            isTamil: isTamil,
                                            showBoth: true,
                                          ),
                                          'patient': TamilTransliterationHelper.formatName(
                                            selectedPatient?.name ?? '',
                                            isTamil: isTamil,
                                            showBoth: true,
                                          ),
                                          'date': dateCtrl.text,
                                          'time': timeCtrl.text,
                                        },
                                        fallback:
                                            'Nurse "${selectedNurse?.fullname}" is already scheduled for "${selectedPatient?.name}" on ${dateCtrl.text} at ${timeCtrl.text}.',
                                      ),
                                  style: const TextStyle(
                                    color: Colors.red,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else if (isDuplicatePatientDate) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.warning_amber_rounded,
                                color: Colors.red,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  '⚠️ ' +
                                      context.tr(
                                        'visit_already_scheduled_warning',
                                        params: {
                                          'patient': TamilTransliterationHelper.formatName(
                                            selectedPatient?.name ?? '',
                                            isTamil: isTamil,
                                            showBoth: true,
                                          ),
                                          'date': dateCtrl.text,
                                          'time': timeCtrl.text,
                                        },
                                        fallback:
                                            'A home visit is already scheduled for "${selectedPatient?.name}" on ${dateCtrl.text} at ${timeCtrl.text}. You can schedule another shift (e.g. Night Shift) at a different time.',
                                      ),
                                  style: const TextStyle(
                                    color: Colors.red,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () => Navigator.of(dialogCtx).pop(),
                  child: Text(
                    context.tr('cancel', fallback: 'Cancel'),
                    style: const TextStyle(color: Colors.grey),
                  ),
                ),
                ElevatedButton(
                  style: AppTheme.dangerButton,
                  onPressed:
                      (isSubmitting ||
                          hasValidationError ||
                          selectedNurse == null ||
                          selectedPatient == null)
                      ? null
                      : () async {
                          setDialogState(() => isSubmitting = true);
                          final homeVisitCtrl = Provider.of<HomeVisitController>(
                            context,
                            listen: false,
                          );

                          final newVisit = await homeVisitCtrl.createVisit({
                            'nurse_id': selectedNurse!.id,
                            'patient_id': selectedPatient!.id,
                            'scheduled_date': apiDateStr,
                            'scheduled_time': timeCtrl.text.trim(),
                            'visit_address': addressCtrl.text,
                            'carried_items': [],
                          });

                          if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();

                          if (newVisit != null) {
                            await homeVisitCtrl.fetchVisits();
                            if (context.mounted) {
                              final nurseName = TamilTransliterationHelper.formatName(
                                selectedNurse!.fullname,
                                isTamil: isTamil,
                                showBoth: false,
                              );
                              final patientName = TamilTransliterationHelper.formatName(
                                selectedPatient!.name,
                                isTamil: isTamil,
                                showBoth: false,
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    context.tr(
                                      'home_visit_scheduled_success_nurse',
                                      params: {
                                        'visitNum': newVisit.visitNumber,
                                        'time': timeCtrl.text,
                                        'patient': patientName,
                                        'nurse': nurseName,
                                      },
                                      fallback:
                                          'Home visit ${newVisit.visitNumber} (${timeCtrl.text}) scheduled for ${selectedPatient!.name} with Nurse ${selectedNurse!.fullname}!',
                                    ),
                                  ),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            }
                          } else if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  homeVisitCtrl.errorMessage ??
                                      context.tr(
                                        'failed_to_schedule_visit',
                                        fallback: 'Failed to schedule home visit.',
                                      ),
                                ),
                                backgroundColor: AppTheme.dangerColor,
                              ),
                            );
                          }
                        },
                  child: Text(
                    isSubmitting
                        ? context.tr('scheduling_in_progress', fallback: 'Scheduling...')
                        : context.tr('schedule_visit_action', fallback: 'Schedule Visit'),
                  ),
                ),
              ],
            );
          },
          ),
        ),
      ),
    );
  }


  // --- Helpers & Dialogs ---

  void _showShiftDialog(Map<String, dynamic>? shift) {
    final nameCtrl = TextEditingController(text: shift?['name'] ?? '');
    String? nameError;
    String? dialogError;
    bool isSaving = false;
    TimeOfDay? startTime = shift != null
        ? TimeOfDay(
            hour: int.parse(shift['start_time'].split(':')[0]),
            minute: int.parse(shift['start_time'].split(':')[1]),
          )
        : null;
    TimeOfDay? endTime = shift != null
        ? TimeOfDay(
            hour: int.parse(shift['end_time'].split(':')[0]),
            minute: int.parse(shift['end_time'].split(':')[1]),
          )
        : null;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return AlertDialog(
              title: Text(
                shift == null ? 'Define Shift Schedule' : 'Edit Shift Schedule',
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (dialogError != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppTheme.dangerColor.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppTheme.dangerColor.withOpacity(0.4)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.error_outline, size: 20, color: AppTheme.dangerColor),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                dialogError!,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: AppTheme.dangerColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    TextField(
                      controller: nameCtrl,
                      maxLength: 30,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z\s]')),
                      ],
                      onChanged: (val) {
                        setDialogState(() {
                          dialogError = null;
                          final trimmed = val.trim();
                          if (trimmed.isEmpty) {
                            nameError = 'Shift Name is required.';
                          } else if (trimmed.length < 2) {
                            nameError = 'Shift Name must be at least 2 characters.';
                          } else if (RegExp(r'[0-9]').hasMatch(val)) {
                            nameError = 'Numbers are not allowed in Shift Name.';
                          } else if (RegExp(r'[^a-zA-Z\s]').hasMatch(val)) {
                            nameError = 'Special characters are not allowed in Shift Name.';
                          } else {
                            nameError = null;
                          }
                        });
                      },
                      decoration: InputDecoration(
                        labelText: 'Shift Name',
                        hintText: 'e.g., Morning, Evening, Night',
                        counterText: '',
                        errorText: nameError,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          startTime != null
                              ? 'Start Time: ${startTime!.format(dialogCtx)}'
                              : 'Choose Start Time',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        TextButton(
                          onPressed: () async {
                            final picked = await showTimePicker(
                              context: dialogCtx,
                              initialTime:
                                  startTime ??
                                  const TimeOfDay(hour: 8, minute: 0),
                            );
                            if (picked != null) {
                              setDialogState(() {
                                startTime = picked;
                                dialogError = null;
                              });
                            }
                          },
                          child: const Text('Pick'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          endTime != null
                              ? 'End Time: ${endTime!.format(dialogCtx)}'
                              : 'Choose End Time',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        TextButton(
                          onPressed: () async {
                            final picked = await showTimePicker(
                              context: dialogCtx,
                              initialTime:
                                  endTime ?? const TimeOfDay(hour: 16, minute: 0),
                            );
                            if (picked != null) {
                              setDialogState(() {
                                endTime = picked;
                                dialogError = null;
                              });
                            }
                          },
                          child: const Text('Pick'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF4A5568),
                    side: const BorderSide(color: Color(0xFFE2E8F0)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 18,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    minimumSize: const Size(130, 48),
                  ),
                  onPressed: isSaving ? null : () {
                    ModalHistoryHelper.skipNextHistoryBack();
                    Navigator.pop(dialogCtx);
                  },
                  child: const Text(
                    'Cancel',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.logoRed,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 18,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    minimumSize: const Size(130, 48),
                    elevation: 0,
                  ),
                  onPressed: isSaving
                      ? null
                      : () async {
                          final trimmedName = nameCtrl.text.trim();
                          String? validationMsg;
                          if (trimmedName.isEmpty) {
                            validationMsg = 'Shift Name is required.';
                          } else if (trimmedName.length < 2) {
                            validationMsg = 'Shift Name must be at least 2 characters.';
                          } else if (trimmedName.length > 30) {
                            validationMsg = 'Shift Name cannot exceed 30 characters.';
                          } else if (RegExp(r'[0-9]').hasMatch(nameCtrl.text)) {
                            validationMsg = 'Numbers are not allowed in Shift Name.';
                          } else if (RegExp(r'[^a-zA-Z\s]').hasMatch(nameCtrl.text)) {
                            validationMsg = 'Special characters are not allowed in Shift Name.';
                          } else if (startTime == null || endTime == null) {
                            validationMsg = 'Please complete both start and end time.';
                          } else if (startTime!.hour == endTime!.hour && startTime!.minute == endTime!.minute) {
                            validationMsg = 'Shift start time and end time cannot be identical.';
                          }

                          if (validationMsg != null) {
                            setDialogState(() {
                              if (trimmedName.isEmpty ||
                                  trimmedName.length < 2 ||
                                  RegExp(r'[0-9]').hasMatch(nameCtrl.text) ||
                                  RegExp(r'[^a-zA-Z\s]').hasMatch(nameCtrl.text)) {
                                nameError = validationMsg;
                              }
                              dialogError = validationMsg;
                            });
                            return;
                          }

                          final startStr =
                              '${startTime!.hour.toString().padLeft(2, '0')}:${startTime!.minute.toString().padLeft(2, '0')}:00';
                          final endStr =
                              '${endTime!.hour.toString().padLeft(2, '0')}:${endTime!.minute.toString().padLeft(2, '0')}:00';
                          final startPrefix = startStr.substring(0, 5);
                          final endPrefix = endStr.substring(0, 5);

                          // Check duplicate timings in existing shifts
                          final dup = _shifts.firstWhere(
                            (s) {
                              if (shift != null && s['id'] == shift['id']) return false;
                              final sStart = s['start_time'].toString().substring(0, 5);
                              final sEnd = s['end_time'].toString().substring(0, 5);
                              return sStart == startPrefix && sEnd == endPrefix;
                            },
                            orElse: () => {},
                          );
                          if (dup.isNotEmpty) {
                            final dupName = dup['name'] ?? 'existing shift';
                            setDialogState(() {
                              dialogError =
                                  'A shift with this time range already exists ($dupName). Duplicate shift timings are not allowed.';
                            });
                            return;
                          }

                          try {
                            setDialogState(() {
                              isSaving = true;
                              dialogError = null;
                            });
                            if (shift == null) {
                              await _shiftCtrl.createShift(
                                trimmedName,
                                startStr,
                                endStr,
                              );
                            } else {
                              await _shiftCtrl.updateShift(
                                shift['id'],
                                trimmedName,
                                startStr,
                                endStr,
                              );
                            }
                            ModalHistoryHelper.skipNextHistoryBack();
                            Navigator.pop(dialogCtx);
                            // Partial async update of shifts without full page reload
                            _shiftCtrl.fetchShifts().then((shifts) {
                              if (mounted) {
                                setState(() => _shifts = List<Map<String, dynamic>>.from(shifts));
                              }
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Shift schedule saved successfully!'),
                                backgroundColor: Colors.green,
                              ),
                            );
                          } catch (e) {
                            final cleanMsg = e
                                .toString()
                                .replaceAll('Exception: ', '')
                                .replaceAll('Error: ', '')
                                .trim();
                            setDialogState(() {
                              isSaving = false;
                              dialogError = cleanMsg.isNotEmpty
                                  ? cleanMsg
                                  : 'Unable to save shift schedule. Please try again.';
                            });
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Save',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _deleteShift(int id) async {
    final shiftToDelete = _shifts.firstWhere((s) => s['id'] == id, orElse: () => {});
    final delName = (shiftToDelete['name'] ?? shiftToDelete['shift_name'] ?? '').toString().trim().toLowerCase();
    final delCode = (shiftToDelete['code'] ?? '').toString().trim().toUpperCase();
    if (['morning', 'evening', 'night'].contains(delName) || ['MOR', 'EVE', 'NIG'].contains(delCode)) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Predefined main shift schedules (Morning, Evening, Night) cannot be deleted as they are required for regular hospital operations.'),
          backgroundColor: AppTheme.dangerColor,
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text(
          'Delete Shift',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const SizedBox(
          width: 440,
          child: Text(
            'Are you sure you want to delete this shift schedule? All associated allocations will be deleted.',
            softWrap: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              ModalHistoryHelper.skipNextHistoryBack();
              Navigator.pop(ctx, false);
            },
            style: AppTheme.cancelButton,
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              ModalHistoryHelper.skipNextHistoryBack();
              Navigator.pop(ctx, true);
            },
            style: AppTheme.dangerButton,
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      // Instantaneous optimistic removal
      setState(() {
        _shifts.removeWhere((s) => s['id'] == id);
      });
      try {
        await _shiftCtrl.deleteShift(id);
        _shiftCtrl.fetchShifts().then((shifts) {
          if (mounted) {
            setState(() => _shifts = List<Map<String, dynamic>>.from(shifts));
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Shift schedule deleted successfully!')),
        );
      } catch (e) {
        _shiftCtrl.fetchShifts().then((shifts) {
          if (mounted) {
            setState(() => _shifts = List<Map<String, dynamic>>.from(shifts));
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _submitAllocation() async {
    if (_selectedAllocNurse == null ||
        _selectedAllocShift == null ||
        _selectedAllocWard == null ||
        _selectedAllocDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select Nurse, Shift, Ward, and Date.'),
        ),
      );
      return;
    }

    final dateStr = DateFormat('yyyy-MM-dd').format(_selectedAllocDate!);

    try {
      await _shiftCtrl.createAllocation(
        _selectedAllocNurse!.id,
        _selectedAllocShift!['id'],
        _selectedAllocWard!,
        dateStr,
      );
      setState(() {
        _selectedAllocNurse = null;
        _selectedAllocShift = null;
        _selectedAllocWard = null;
        _selectedAllocDate = null;
      });
      _loadShiftData();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nurse allocated successfully!')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _deleteAllocation(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text(
          'Delete Allocation',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const SizedBox(
          width: 440,
          child: Text(
            'Are you sure you want to delete this nurse shift allocation? If part of a weekly roster, only this single day will be removed and the remaining days will be preserved.',
            softWrap: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              ModalHistoryHelper.skipNextHistoryBack();
              Navigator.pop(ctx, false);
            },
            style: AppTheme.cancelButton,
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              ModalHistoryHelper.skipNextHistoryBack();
              Navigator.pop(ctx, true);
            },
            style: AppTheme.dangerButton,
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      try {
        await _shiftCtrl.deleteAllocation(id);
        if (mounted) {
          setState(() {
            _allocations.removeWhere((a) => a['id'] == id);
            _rosters.removeWhere((r) => r['id'] == id);
          });
          _loadShiftData();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  'Allocation removed successfully! Remaining weekly roster preserved.'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          final cleanMsg = e.toString().replaceAll('Exception: ', '').trim();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(cleanMsg.isNotEmpty ? cleanMsg : 'Error deleting allocation.'),
              backgroundColor: AppTheme.dangerColor,
            ),
          );
        }
      }
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // MEDICATION CATALOG MANAGEMENT
  // ─────────────────────────────────────────────────────────────────────────

  final List<Map<String, dynamic>> _medicationCatalog = [];
  bool _isMedCatalogLoading = false;
  String? _medCatalogError;
  String _medCatalogSearch = '';
  String _selectedMedCategoryFilter = 'Total';
  int _medCatalogCurrentPage = 0;
  final int _medCatalogItemsPerPage = 10;
  final TextEditingController _medSearchController = TextEditingController();

  String get _medBaseUrl => ApiEndpoints.baseUrl;

  Future<void> _loadMedicationCatalog() async {
    if (!mounted) return;
    setState(() {
      _isMedCatalogLoading = true;
      _medCatalogError = null;
    });
    try {
      final url = '$_medBaseUrl/inventory/medicine-catalog';
      final resp = await ApiService.get(url);
      final body = ApiService.decodeJsonResponse(resp);
      if (mounted) {
        setState(() {
          _medicationCatalog.clear();
          _medicationCatalog.addAll(
            List<Map<String, dynamic>>.from(body['data'] ?? []),
          );
          _isMedCatalogLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _medCatalogError = e.toString().replaceFirst('Exception: ', '');
          _isMedCatalogLoading = false;
        });
      }
    }
  }

  Future<void> _showAddMedicationDialog(bool isMobile) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final unitCtrl = TextEditingController();
    final stockCtrl = TextEditingController();
    final thresholdCtrl = TextEditingController();
    String? selectedCategory;
    bool isControlled = false;
    bool isSaving = false;

    final categories = ['Medicine', 'ICU Consumable', 'Surgical Item'];
    final defaultUnits = [
      'tabs',
      'caps',
      'vials',
      'bags',
      'pcs',
      'pairs',
      'ml',
      'mg',
      'strips',
    ];

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setD) {
          return AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.medication_outlined,
                    color: AppTheme.primaryColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  context.tr('add_new_medication', fallback: 'Add New Medication'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                ),
              ],
            ),
            content: SizedBox(
              width: isMobile ? double.infinity : 440,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Medication Name
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${context.tr('medicine_name', fallback: 'Medication Name')} ',
                              style: TextStyle(
                                fontFamily: 'Manrope',
                                color: Colors.grey.shade700,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const TextSpan(
                              text: '*',
                              style: TextStyle(
                                color: Colors.red,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: nameCtrl,
                        keyboardType: TextInputType.text,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[a-zA-Z0-9\s.,/#\-\(\):;%+]'),
                          ),
                          LengthLimitingTextInputFormatter(80),
                        ],
                        decoration: AppTheme.standardInputDecoration(
                          label: null,
                          prefixIcon: Icons.medication,
                          hintText: 'e.g. Aspirin 75mg',
                        ).copyWith(counterText: ''),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Medication name is required';
                          }
                          final clean = v.trim();
                          if (clean.length < 3) {
                            return 'Must be at least 3 characters';
                          }
                          if (!RegExp(r'[a-zA-Z]').hasMatch(clean)) {
                            return 'Medication name must contain alphabetical characters';
                          }
                          final words = clean
                              .split(RegExp(r'\s+'))
                              .where((w) => w.isNotEmpty)
                              .toList();
                          if (words.length > 80) {
                            return 'Medication name cannot exceed 80 words';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      // Category
                      CustomDropdownSearch(
                        label: context.tr('med_category', fallback: 'Category'),
                        requiredMark: true,
                        hint: 'Select category',
                        value: selectedCategory,
                        dropdownItems: categories,
                        onChanged: (val) {
                          if (val != null) setD(() => selectedCategory = val);
                        },
                        validator: (v) =>
                            v == null || v.isEmpty || !categories.contains(v)
                            ? 'Please select a category'
                            : null,
                      ),
                      const SizedBox(height: 14),

                      // Default Unit
                      CustomDropdownSearch(
                        label: context.tr('med_default_unit', fallback: 'Default Unit'),
                        requiredMark: true,
                        hint: 'Select unit',
                        value: unitCtrl.text.isEmpty ? null : unitCtrl.text,
                        dropdownItems: defaultUnits,
                        onChanged: (val) {
                          if (val != null) setD(() => unitCtrl.text = val);
                        },
                        validator: (v) =>
                            v == null || v.isEmpty || !defaultUnits.contains(v)
                            ? 'Please select a unit'
                            : null,
                      ),
                      const SizedBox(height: 14),

                      // Stock Quantity & Alert Threshold
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.tr('med_initial_stock', fallback: 'Initial Stock Quantity'),
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    color: Colors.grey.shade700,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: stockCtrl,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(6),
                                  ],
                                  decoration: AppTheme.standardInputDecoration(
                                    label: null,
                                    prefixIcon: Icons.inventory_2_outlined,
                                    hintText: 'Enter stock quantity',
                                  ).copyWith(counterText: ''),
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return 'Please enter initial stock quantity';
                                    }
                                    final num = int.tryParse(v.trim());
                                    if (num == null || num < 0) {
                                      return 'Please enter a valid stock quantity (>= 0)';
                                    }
                                    return null;
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.tr('med_low_stock_alert', fallback: 'Low Stock Alert'),
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    color: Colors.grey.shade700,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: thresholdCtrl,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(6),
                                  ],
                                  decoration: AppTheme.standardInputDecoration(
                                    label: null,
                                    prefixIcon: Icons.warning_amber_outlined,
                                    hintText: 'Enter alert threshold',
                                  ).copyWith(counterText: ''),
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return 'Please enter low stock alert threshold';
                                    }
                                    final num = int.tryParse(v.trim());
                                    if (num == null || num <= 0) {
                                      return 'Please enter a threshold greater than 0';
                                    }
                                    return null;
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Controlled Substance Switch
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.lock_outline,
                              size: 18,
                              color: isControlled
                                  ? AppTheme.logoRed
                                  : AppTheme.textSecondaryColor,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    context.tr('med_controlled_substance', fallback: 'Controlled Substance'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                      color: AppTheme.textPrimaryColor,
                                    ),
                                  ),
                                  Text(
                                    context.tr('med_controlled_desc', fallback: 'Requires special prescription & dispensing log'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: isControlled,
                              onChanged: (v) => setD(() => isControlled = v),
                              activeColor: AppTheme.logoRed,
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
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                style: AppTheme.cancelButton,
                child: Text(context.tr('cancel', fallback: 'Cancel')),
              ),
              ElevatedButton(
                onPressed: isSaving
                    ? null
                    : () async {
                        if (selectedCategory == null || selectedCategory!.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Please select a category'),
                              backgroundColor: AppTheme.dangerColor,
                            ),
                          );
                          return;
                        }
                        if (unitCtrl.text.trim().isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Please select a default unit'),
                              backgroundColor: AppTheme.dangerColor,
                            ),
                          );
                          return;
                        }
                        if (!formKey.currentState!.validate()) return;
                        setD(() => isSaving = true);
                        try {
                          final resp = await ApiService.post(
                            '$_medBaseUrl/inventory/medicine-catalog',
                            {
                              'name': nameCtrl.text.trim(),
                              'category': selectedCategory!,
                              'default_unit': unitCtrl.text.trim(),
                              'is_controlled': isControlled,
                              'stock_quantity': int.tryParse(stockCtrl.text.trim()) ?? 0,
                              'threshold': int.tryParse(thresholdCtrl.text.trim()) ?? 10,
                            },
                          );
                          final respBody = ApiService.decodeJsonResponse(resp);
                          if (resp.statusCode == 201 &&
                              respBody['success'] == true) {
                            if (mounted) Navigator.pop(ctx, true);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    respBody['message'] ??
                                        'Medication added successfully',
                                  ),
                                  backgroundColor: Colors.green.shade600,
                                ),
                              );
                            }
                          } else {
                            throw Exception(
                              respBody['message'] ?? 'Failed to add medication',
                            );
                          }
                        } catch (e) {
                          setD(() => isSaving = false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  e.toString().replaceFirst('Exception: ', ''),
                                ),
                                backgroundColor: AppTheme.dangerColor,
                              ),
                            );
                          }
                        }
                      },
                style: AppTheme.primaryButton,
                child: isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(context.tr('add_medication', fallback: 'Add Medication')),
              ),
            ],
          );
        },
      ),
    );

    if (result == true) _loadMedicationCatalog();
  }

  void _showEditMedicationDialog(
    Map<String, dynamic> med, [
    bool isMobile = false,
  ]) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: med['name']?.toString() ?? '');
    final unitCtrl = TextEditingController(
      text: med['default_unit']?.toString() ?? 'tabs',
    );
    final stockCtrl = TextEditingController(
      text: (med['stock_quantity'] ?? 0).toString(),
    );
    final thresholdCtrl = TextEditingController(
      text: (med['threshold'] ?? 10).toString(),
    );
    String selectedCategory = med['category']?.toString() ?? 'Medicine';
    bool isControlled = med['is_controlled'] == true;
    bool isSaving = false;

    final categories = ['Medicine', 'ICU Consumable', 'Surgical Item'];
    if (!categories.contains(selectedCategory)) {
      categories.add(selectedCategory);
    }

    final defaultUnits = [
      'tabs',
      'caps',
      'vials',
      'bags',
      'pcs',
      'pairs',
      'ml',
      'mg',
      'strips',
    ];
    if (!defaultUnits.contains(unitCtrl.text)) {
      defaultUnits.add(unitCtrl.text);
    }

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setD) {
          return AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.edit_outlined,
                    color: AppTheme.primaryColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Edit Medication',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                ),
              ],
            ),
            content: SizedBox(
              width: isMobile ? double.infinity : 440,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Medication Name
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: 'Medication Name ',
                              style: TextStyle(
                                fontFamily: 'Manrope',
                                color: Colors.grey.shade700,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const TextSpan(
                              text: '*',
                              style: TextStyle(
                                color: Colors.red,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: nameCtrl,
                        keyboardType: TextInputType.text,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[a-zA-Z0-9\s.,/#\-\(\):;%+]'),
                          ),
                          LengthLimitingTextInputFormatter(80),
                        ],
                        decoration: AppTheme.standardInputDecoration(
                          label: null,
                          prefixIcon: Icons.medication,
                          hintText: 'e.g. Aspirin 75mg',
                        ).copyWith(counterText: ''),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Medication name is required';
                          }
                          final clean = v.trim();
                          if (clean.length < 3) {
                            return 'Must be at least 3 characters';
                          }
                          if (!RegExp(r'[a-zA-Z]').hasMatch(clean)) {
                            return 'Medication name must contain alphabetical characters';
                          }
                          final words = clean
                              .split(RegExp(r'\s+'))
                              .where((w) => w.isNotEmpty)
                              .toList();
                          if (words.length > 80) {
                            return 'Medication name cannot exceed 80 words';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      // Category
                      CustomDropdownSearch(
                        label: 'Category',
                        requiredMark: true,
                        hint: 'Select category',
                        value: selectedCategory,
                        dropdownItems: categories,
                        onChanged: (val) {
                          if (val != null) setD(() => selectedCategory = val);
                        },
                        validator: (v) =>
                            v == null || v.isEmpty || !categories.contains(v)
                            ? 'Please select a category'
                            : null,
                      ),
                      const SizedBox(height: 14),

                      // Default Unit
                      CustomDropdownSearch(
                        label: 'Default Unit',
                        requiredMark: true,
                        hint: 'Select unit',
                        value: unitCtrl.text,
                        dropdownItems: defaultUnits,
                        onChanged: (val) {
                          if (val != null) setD(() => unitCtrl.text = val);
                        },
                        validator: (v) =>
                            v == null || v.isEmpty || !defaultUnits.contains(v)
                            ? 'Please select a unit'
                            : null,
                      ),
                      const SizedBox(height: 14),

                      // Stock Quantity & Alert Threshold
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Current Stock Quantity',
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    color: Colors.grey.shade700,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: stockCtrl,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(6),
                                  ],
                                  decoration: AppTheme.standardInputDecoration(
                                    label: null,
                                    prefixIcon: Icons.inventory_2_outlined,
                                    hintText: '0',
                                  ).copyWith(counterText: ''),
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return 'Required';
                                    }
                                    return null;
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Low Stock Alert',
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    color: Colors.grey.shade700,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: thresholdCtrl,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(6),
                                  ],
                                  decoration: AppTheme.standardInputDecoration(
                                    label: null,
                                    prefixIcon: Icons.warning_amber_outlined,
                                    hintText: '10',
                                  ).copyWith(counterText: ''),
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return 'Required';
                                    }
                                    return null;
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Controlled Substance Switch
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.lock_outline,
                              size: 18,
                              color: isControlled
                                  ? AppTheme.logoRed
                                  : AppTheme.textSecondaryColor,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Controlled Substance',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                      color: AppTheme.textPrimaryColor,
                                    ),
                                  ),
                                  Text(
                                    'Requires special prescription & dispensing log',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: isControlled,
                              onChanged: (v) => setD(() => isControlled = v),
                              activeColor: AppTheme.logoRed,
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
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                style: AppTheme.cancelButton,
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: isSaving
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setD(() => isSaving = true);
                        try {
                          final resp = await ApiService.put(
                            '$_medBaseUrl/inventory/medicine-catalog/${med['id']}',
                            {
                              'name': nameCtrl.text.trim(),
                              'category': selectedCategory,
                              'default_unit': unitCtrl.text,
                              'is_controlled': isControlled,
                              'stock_quantity': int.tryParse(stockCtrl.text.trim()) ?? 0,
                              'threshold': int.tryParse(thresholdCtrl.text.trim()) ?? 10,
                            },
                          );
                          final respBody = ApiService.decodeJsonResponse(resp);
                          if (resp.statusCode == 200 &&
                              respBody['success'] == true) {
                            if (mounted) Navigator.pop(ctx, true);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    respBody['message'] ??
                                        'Medication updated successfully',
                                  ),
                                  backgroundColor: Colors.green.shade600,
                                ),
                              );
                            }
                          } else {
                            throw Exception(
                              respBody['message'] ??
                                  'Failed to update medication',
                            );
                          }
                        } catch (e) {
                          setD(() => isSaving = false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  e.toString().replaceFirst('Exception: ', ''),
                                ),
                                backgroundColor: AppTheme.dangerColor,
                              ),
                            );
                          }
                        }
                      },
                style: AppTheme.primaryButton,
                child: isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Save Changes'),
              ),
            ],
          );
        },
      ),
    );

    if (result == true) {
      if (_medCatalogSearch.isNotEmpty) {
        _medSearchController.clear();
        _medCatalogSearch = '';
      }
      _loadMedicationCatalog();
    }
  }

  Future<void> _deleteMedication(Map<String, dynamic> med) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text(
          'Remove Medication',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: SizedBox(
          width: 440,
          child: RichText(
            softWrap: true,
            text: TextSpan(
              style: const TextStyle(
                color: AppTheme.textPrimaryColor,
                fontSize: 14,
                height: 1.5,
              ),
              children: [
                const TextSpan(text: 'Are you sure you want to remove '),
                TextSpan(
                  text: '"${med['name']}"',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const TextSpan(
                  text: ' from the medication catalog? This cannot be undone.',
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: AppTheme.cancelButton,
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: AppTheme.dangerButton,
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ApiService.delete(
        '$_medBaseUrl/inventory/medicine-catalog/${med['id']}',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('"${med['name']}" removed from catalog.'),
            backgroundColor: Colors.green.shade600,
          ),
        );
        _loadMedicationCatalog();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
      }
    }
  }

  int _medStockQty(Map<String, dynamic> med) =>
      int.tryParse(med['stock_quantity']?.toString() ?? '0') ?? 0;

  int _medThreshold(Map<String, dynamic> med) =>
      int.tryParse(med['threshold']?.toString() ?? '10') ?? 10;

  bool _isMedLowStock(Map<String, dynamic> med) {
    final qty = _medStockQty(med);
    final thresh = _medThreshold(med);
    return qty > 0 && qty <= thresh;
  }

  Future<void> _showRestockMedicationDialog(Map<String, dynamic> med) async {
    final formKey = GlobalKey<FormState>();
    final qtyCtrl = TextEditingController();
    final supplierCtrl = TextEditingController();
    final batchCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    DateTime? expiryDate;
    DateTime receivedDate = today;
    bool isSubmitting = false;
    String? dialogError;

    final int currentQty = _medStockQty(med);
    final int threshold = _medThreshold(med);
    final String unit = med['default_unit']?.toString() ?? 'tabs';
    final String medName = med['name']?.toString() ?? 'Medicine';

    final result = await showDialog<Map<String, dynamic>?>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setD) {
          final int addQty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
          final int newTotal = currentQty + addQty;

          return AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.local_shipping_outlined, color: AppTheme.primaryColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Restock: $medName',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 460,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (dialogError != null) ...[
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFF87171)),
                          ),
                          child: Text(
                            dialogError!,
                            style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.borderColor),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Current Stock: $currentQty $unit', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            Text('Min Level: $threshold $unit', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        maxLength: 7,
                        onChanged: (_) => setD(() => dialogError = null),
                        decoration: AppTheme.standardInputDecoration(
                          label: 'Restock Quantity ($unit) *',
                          prefixIcon: Icons.add_box_outlined,
                          hintText: 'Enter quantity received',
                        ).copyWith(counterText: ''),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) return 'Restock quantity is required';
                          final val = int.tryParse(v.trim());
                          if (val == null || val <= 0) return 'Quantity must be greater than zero';
                          if (val > 1000000) return 'Quantity cannot exceed 1,000,000';
                          if (currentQty + val > 1000000) return 'Total stock cannot exceed 1,000,000';
                          return null;
                        },
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Updated Stock After Restock: $newTotal $unit',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: newTotal <= threshold ? Colors.orange.shade800 : AppTheme.secondaryColor,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: supplierCtrl,
                        decoration: AppTheme.standardInputDecoration(
                          label: 'Supplier Name *',
                          prefixIcon: Icons.business_outlined,
                          hintText: 'e.g. MedPlus Distributors',
                        ),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Supplier name is required' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: batchCtrl,
                        decoration: AppTheme.standardInputDecoration(
                          label: 'Batch Number *',
                          prefixIcon: Icons.qr_code_2_outlined,
                          hintText: 'e.g. B-2026-041',
                        ),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Batch number is required' : null,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: dialogCtx,
                                  initialDate: expiryDate ?? today.add(const Duration(days: 365)),
                                  firstDate: today,
                                  lastDate: today.add(const Duration(days: 3650)),
                                );
                                if (picked != null) {
                                  setD(() {
                                    expiryDate = picked;
                                    dialogError = null;
                                  });
                                }
                              },
                              child: InputDecorator(
                                decoration: AppTheme.standardInputDecoration(
                                  label: 'Expiry Date *',
                                  prefixIcon: Icons.event_outlined,
                                ),
                                child: Text(
                                  expiryDate == null
                                      ? 'Select expiry date'
                                      : DateFormat('dd MMM yyyy').format(expiryDate!),
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: expiryDate == null ? Colors.grey.shade500 : AppTheme.textPrimaryColor,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: dialogCtx,
                                  initialDate: receivedDate,
                                  firstDate: today.subtract(const Duration(days: 365)),
                                  lastDate: today,
                                );
                                if (picked != null) {
                                  setD(() {
                                    receivedDate = picked;
                                    dialogError = null;
                                  });
                                }
                              },
                              child: InputDecorator(
                                decoration: AppTheme.standardInputDecoration(
                                  label: 'Received Date *',
                                  prefixIcon: Icons.calendar_today_outlined,
                                ),
                                child: Text(
                                  DateFormat('dd MMM yyyy').format(receivedDate),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.textPrimaryColor,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: notesCtrl,
                        decoration: AppTheme.standardInputDecoration(
                          label: 'Remarks (Optional)',
                          prefixIcon: Icons.notes_outlined,
                          hintText: 'Invoice no. or delivery notes',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.pop(dialogCtx, null),
                style: AppTheme.cancelButton,
                child: const Text('Cancel'),
              ),
              ElevatedButton.icon(
                style: AppTheme.primaryButton,
                icon: isSubmitting
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.check_circle_outline, size: 16),
                label: const Text('Confirm Restock'),
                onPressed: isSubmitting
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        if (expiryDate == null) {
                          setD(() => dialogError = 'Please select an expiry date.');
                          return;
                        }
                        if (expiryDate!.isBefore(today)) {
                          setD(() => dialogError = 'Expiry date cannot be a past date.');
                          return;
                        }
                        setD(() {
                          isSubmitting = true;
                          dialogError = null;
                        });
                        try {
                          final userName = Provider.of<AuthProvider>(context, listen: false).user?.fullname ?? 'Admin';
                          final resp = await ApiService.post(
                            '$_medBaseUrl/inventory/medicine-catalog/${med['id']}/restock',
                            {
                              'quantity_added': int.parse(qtyCtrl.text.trim()),
                              'supplier_name': supplierCtrl.text.trim(),
                              'batch_number': batchCtrl.text.trim(),
                              'expiry_date': expiryDate!.toIso8601String().split('T').first,
                              'received_date': receivedDate.toIso8601String().split('T').first,
                              'restocked_by': userName,
                              'notes': notesCtrl.text.trim(),
                            },
                          );
                          final body = ApiService.decodeJsonResponse(resp);
                          if ((resp.statusCode == 200 || resp.statusCode == 201) && body['success'] == true) {
                            if (dialogCtx.mounted) {
                              Navigator.pop(dialogCtx, Map<String, dynamic>.from(body['data'] ?? {}));
                            }
                          } else {
                            throw Exception(body['message'] ?? 'Failed to restock medicine');
                          }
                        } catch (e) {
                          setD(() {
                            isSubmitting = false;
                            dialogError = e.toString().replaceFirst('Exception: ', '').replaceFirst('Error: ', '');
                          });
                        }
                      },
              ),
            ],
          );
        },
      ),
    );

    if (result != null && result.isNotEmpty && mounted) {
      final newQty = result['new_quantity'];
      final newExpiry = result['expiry_date'];
      setState(() {
        final idx = _medicationCatalog.indexWhere((m) => m['id'] == med['id']);
        if (idx != -1) {
          _medicationCatalog[idx] = {
            ..._medicationCatalog[idx],
            'stock_quantity': newQty,
            'in_stock': (int.tryParse(newQty?.toString() ?? '0') ?? 0) > 0,
            if (newExpiry != null) 'expiry_date': newExpiry,
          };
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Restocked $medName successfully. Updated stock: $newQty $unit'),
          backgroundColor: AppTheme.secondaryColor,
        ),
      );
      await _loadMedicationCatalog();
    }
  }

  Future<void> _showRestockHistoryDialog(Map<String, dynamic> med) async {
    final String medName = med['name']?.toString() ?? 'Medicine';
    final String unit = med['default_unit']?.toString() ?? 'tabs';
    List<dynamic> history = [];
    String? errorMsg;
    bool isLoading = true;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setD) {
          if (isLoading && errorMsg == null && history.isEmpty) {
            ApiService.get('$_medBaseUrl/inventory/medicine-catalog/${med['id']}/restock-history')
                .then((resp) {
              final body = ApiService.decodeJsonResponse(resp);
              if (!dialogCtx.mounted) return;
              setD(() {
                isLoading = false;
                if (resp.statusCode == 200 && body['success'] == true) {
                  history = body['data'] ?? [];
                } else {
                  errorMsg = body['message'] ?? 'Failed to load restock history';
                }
              });
            }).catchError((e) {
              if (!dialogCtx.mounted) return;
              setD(() {
                isLoading = false;
                errorMsg = e.toString().replaceFirst('Exception: ', '');
              });
            });
          }

          return AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.history_rounded, color: AppTheme.primaryColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Restock History: $medName',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 560,
              height: 360,
              child: isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : errorMsg != null
                      ? Center(child: Text(errorMsg!, style: const TextStyle(color: AppTheme.dangerColor)))
                      : history.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.inventory_2_outlined, size: 42, color: Colors.grey.shade400),
                                  const SizedBox(height: 10),
                                  const Text('No restock transactions recorded yet.', style: TextStyle(color: AppTheme.textSecondaryColor)),
                                ],
                              ),
                            )
                          : ListView.separated(
                              itemCount: history.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 10),
                              itemBuilder: (_, idx) {
                                final h = history[idx];
                                final recDate = DateTime.tryParse(h['received_date']?.toString() ?? '');
                                final expDate = DateTime.tryParse(h['expiry_date']?.toString() ?? '');
                                return Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: AppTheme.borderColor),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            '+${h['quantity_added']} $unit (${h['previous_quantity']} → ${h['new_quantity']} $unit)',
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.secondaryColor),
                                          ),
                                          Text(
                                            recDate != null ? DateFormat('dd MMM yyyy').format(recDate) : '-',
                                            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor, fontWeight: FontWeight.w600),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 14,
                                        runSpacing: 4,
                                        children: [
                                          Text('Supplier: ${h['supplier_name'] ?? '-'}', style: const TextStyle(fontSize: 12)),
                                          Text('Batch: ${h['batch_number'] ?? '-'}', style: const TextStyle(fontSize: 12)),
                                          Text('Expiry: ${expDate != null ? DateFormat('dd MMM yyyy').format(expDate) : '-'}', style: const TextStyle(fontSize: 12)),
                                        ],
                                      ),
                                      if ((h['restocked_by'] ?? '').toString().isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          'Recorded by: ${h['restocked_by']}',
                                          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              },
                            ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Close'),
              ),
              ElevatedButton.icon(
                style: AppTheme.primaryButton,
                onPressed: () {
                  Navigator.pop(dialogCtx);
                  _showRestockMedicationDialog(med);
                },
                icon: const Icon(Icons.add_box_outlined, size: 16),
                label: const Text('Restock Now'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildMedicationCatalog(bool isMobile) {
    // Load on first access
    if (_medicationCatalog.isEmpty &&
        !_isMedCatalogLoading &&
        _medCatalogError == null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _loadMedicationCatalog(),
      );
    }

    final filtered = _medicationCatalog.where((m) {
      final nameStr = m['name']?.toString() ?? '';
      final catStr = m['category']?.toString() ?? '';
      final matchesSearch =
          _medCatalogSearch.trim().isEmpty ||
          nameStr.toLowerCase().contains(
            _medCatalogSearch.toLowerCase(),
          ) ||
          catStr.toLowerCase().contains(
            _medCatalogSearch.toLowerCase(),
          );

      final matchesCategory = () {
        if (_selectedMedCategoryFilter == 'Total') return true;
        if (_selectedMedCategoryFilter == 'Controlled') {
          return m['is_controlled'] == true;
        }
        if (_selectedMedCategoryFilter == 'In Stock') {
          final qty = _medStockQty(m);
          final thresh = _medThreshold(m);
          return qty > thresh;
        }
        if (_selectedMedCategoryFilter == 'Low Stock') {
          return _isMedLowStock(m);
        }
        if (_selectedMedCategoryFilter == 'Out of Stock') {
          return _medStockQty(m) == 0;
        }
        return m['category'] == _selectedMedCategoryFilter;
      }();

      return matchesSearch && matchesCategory;
    }).toList();

    final totalItems = filtered.length;
    final totalPages = (totalItems / _medCatalogItemsPerPage).ceil();

    if (_medCatalogCurrentPage >= totalPages && totalPages > 0) {
      _medCatalogCurrentPage = totalPages - 1;
    }
    if (_medCatalogCurrentPage < 0) _medCatalogCurrentPage = 0;

    final paginatedItems = filtered
        .skip(_medCatalogCurrentPage * _medCatalogItemsPerPage)
        .take(_medCatalogItemsPerPage)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Header Bar ──────────────────────────────────────────────────────
        Container(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
          decoration: const BoxDecoration(color: Colors.transparent),
          child: isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildMedCatalogHeaderTitle(),
                    const SizedBox(height: 12),
                    _buildMedCatalogSearchBar(),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _buildMedCatalogHeaderTitle(),
                    const Spacer(),
                    SizedBox(
                      width: 440,
                      child: _buildMedCatalogSearchBar(),
                    ),
                  ],
                ),
        ),

        // ── Stats & Actions Row ──────────────────────────────────────────────
        Padding(
          padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
          child: isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: [
                          _buildMedStatChip(
                            Icons.medication_outlined,
                            AppTheme.primaryColor,
                            'Total',
                            context.tr('med_total', fallback: 'Total'),
                            '${_medicationCatalog.length}',
                          ),
                          const SizedBox(width: 8),
                          _buildMedStatChip(
                            Icons.science_outlined,
                            AppTheme.secondaryColor,
                            'Medicine',
                            context.tr('medicines', fallback: 'Medicine'),
                            '${_medicationCatalog.where((m) => m['category'] == 'Medicine').length}',
                          ),
                          const SizedBox(width: 8),
                          _buildMedStatChip(
                            Icons.local_hospital_outlined,
                            const Color(0xFF7C3AED),
                            'ICU Consumable',
                            context.tr('med_icu_consumable', fallback: 'ICU Consumable'),
                            '${_medicationCatalog.where((m) => m['category'] == 'ICU Consumable').length}',
                          ),
                          const SizedBox(width: 8),
                          _buildMedStatChip(
                            Icons.content_cut_outlined,
                            const Color(0xFFF59E0B),
                            'Surgical Item',
                            context.tr('med_surgical_item', fallback: 'Surgical Item'),
                            '${_medicationCatalog.where((m) => m['category'] == 'Surgical Item').length}',
                          ),
                          const SizedBox(width: 8),
                          _buildMedStatChip(
                            Icons.check_circle_outline,
                            AppTheme.secondaryColor,
                            'In Stock',
                            context.tr('med_in_stock', fallback: 'In Stock'),
                            '${_medicationCatalog.where((m) => _medStockQty(m) > _medThreshold(m)).length}',
                          ),
                          const SizedBox(width: 8),
                          _buildMedStatChip(
                            Icons.warning_amber_rounded,
                            Colors.orange.shade800,
                            'Low Stock',
                            'Low Stock',
                            '${_medicationCatalog.where(_isMedLowStock).length}',
                          ),
                          const SizedBox(width: 8),
                          _buildMedStatChip(
                            Icons.remove_circle_outline,
                            AppTheme.dangerColor,
                            'Out of Stock',
                            context.tr('med_out_of_stock', fallback: 'Out of Stock'),
                            '${_medicationCatalog.where((m) => _medStockQty(m) == 0).length}',
                          ),
                          const SizedBox(width: 8),
                          _buildMedStatChip(
                            Icons.lock_outline,
                            AppTheme.dangerColor,
                            'Controlled',
                            context.tr('med_controlled_substance', fallback: 'Controlled'),
                            '${_medicationCatalog.where((m) => m['is_controlled'] == true).length}',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 38,
                      child: ElevatedButton.icon(
                        onPressed: () => _showAddMedicationDialog(isMobile),
                        style: AppTheme.primaryButton.copyWith(
                          padding: WidgetStateProperty.all(
                            const EdgeInsets.symmetric(horizontal: 16),
                          ),
                          shape: WidgetStateProperty.all(
                            RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                        icon: const Icon(Icons.add, size: 16),
                        label: Text(
                          context.tr('add_medication', fallback: 'Add Medication'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          children: [
                            _buildMedStatChip(
                              Icons.medication_outlined,
                              AppTheme.primaryColor,
                              'Total',
                              context.tr('med_total', fallback: 'Total'),
                              '${_medicationCatalog.length}',
                            ),
                            const SizedBox(width: 8),
                            _buildMedStatChip(
                              Icons.science_outlined,
                              AppTheme.secondaryColor,
                              'Medicine',
                              context.tr('medicines', fallback: 'Medicine'),
                              '${_medicationCatalog.where((m) => m['category'] == 'Medicine').length}',
                            ),
                            const SizedBox(width: 8),
                            _buildMedStatChip(
                              Icons.local_hospital_outlined,
                              const Color(0xFF7C3AED),
                              'ICU Consumable',
                              context.tr('med_icu_consumable', fallback: 'ICU Consumable'),
                              '${_medicationCatalog.where((m) => m['category'] == 'ICU Consumable').length}',
                            ),
                            const SizedBox(width: 8),
                            _buildMedStatChip(
                              Icons.content_cut_outlined,
                              const Color(0xFFF59E0B),
                              'Surgical Item',
                              context.tr('med_surgical_item', fallback: 'Surgical Item'),
                              '${_medicationCatalog.where((m) => m['category'] == 'Surgical Item').length}',
                            ),
                            const SizedBox(width: 8),
                            _buildMedStatChip(
                              Icons.check_circle_outline,
                              AppTheme.secondaryColor,
                              'In Stock',
                              context.tr('med_in_stock', fallback: 'In Stock'),
                              '${_medicationCatalog.where((m) => _medStockQty(m) > _medThreshold(m)).length}',
                            ),
                            const SizedBox(width: 8),
                            _buildMedStatChip(
                              Icons.warning_amber_rounded,
                              Colors.orange.shade800,
                              'Low Stock',
                              'Low Stock',
                              '${_medicationCatalog.where(_isMedLowStock).length}',
                            ),
                            const SizedBox(width: 8),
                            _buildMedStatChip(
                              Icons.remove_circle_outline,
                              AppTheme.dangerColor,
                              'Out of Stock',
                              context.tr('med_out_of_stock', fallback: 'Out of Stock'),
                              '${_medicationCatalog.where((m) => _medStockQty(m) == 0).length}',
                            ),
                            const SizedBox(width: 8),
                            _buildMedStatChip(
                              Icons.lock_outline,
                              AppTheme.dangerColor,
                              'Controlled',
                              context.tr('med_controlled_substance', fallback: 'Controlled'),
                              '${_medicationCatalog.where((m) => m['is_controlled'] == true).length}',
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    SizedBox(
                      height: 34,
                      child: ElevatedButton.icon(
                        onPressed: () => _showAddMedicationDialog(isMobile),
                        style: AppTheme.primaryButton.copyWith(
                          padding: WidgetStateProperty.all(
                            const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          shape: WidgetStateProperty.all(
                            RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                        icon: const Icon(Icons.add, size: 16),
                        label: Text(
                          context.tr('add_medication', fallback: 'Add Medication'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 12),

        // ── Low Stock Alert Banner ───────────────────────────────────────────
        if (!_isMedCatalogLoading && _medicationCatalog.any(_isMedLowStock))
          Padding(
            padding: EdgeInsets.fromLTRB(isMobile ? 16 : 24, 0, isMobile ? 16 : 24, 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.orange.shade300),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Colors.orange.shade800, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Low Stock Alert: ${_medicationCatalog.where(_isMedLowStock).length} medicine(s) are at or below minimum stock level and require restocking.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.orange.shade900,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _selectedMedCategoryFilter = _selectedMedCategoryFilter == 'Low Stock' ? 'Total' : 'Low Stock';
                        _medCatalogCurrentPage = 0;
                      });
                    },
                    child: Text(
                      _selectedMedCategoryFilter == 'Low Stock' ? 'Show All' : 'View Low Stock',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.orange.shade900),
                    ),
                  ),
                ],
              ),
            ),
          ),

        // ── Content ──────────────────────────────────────────────────────────
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: _isMedCatalogLoading
                ? const Center(child: CircularProgressIndicator())
                : _medCatalogError != null
                ? _buildMedCatalogError()
                : filtered.isEmpty
                ? _buildMedCatalogEmpty()
                : isMobile
                ? _buildMedCatalogMobileList(paginatedItems, totalPages)
                : _buildMedCatalogDesktopTable(
                    paginatedItems,
                    totalPages,
                    totalItems,
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildMedCatalogHeaderTitle() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.medication_outlined,
                color: AppTheme.primaryColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              context.tr('medication_catalog_title', fallback: 'Medication Catalog'),
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimaryColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          context.tr('medication_catalog_desc', fallback: 'Manage the master list of medications used across the system'),
          style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
        ),
      ],
    );
  }

  Widget _buildMedCatalogSearchBar() {
    return TextField(
      controller: _medSearchController,
      style: const TextStyle(fontSize: 13),
      decoration:
          AppTheme.standardInputDecoration(
            label: null,
            prefixIcon: Icons.search,
            hintText: context.tr('search_by_medicine_name', fallback: 'Search by medicine name'),
          ).copyWith(
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: Color(0xFFE2E8F0),
                width: 1.0,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: Color(0xFFE2E8F0),
                width: 1.0,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: AppTheme.primaryColor,
                width: 1.4,
              ),
            ),
            suffixIcon: _medCatalogSearch.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, size: 16),
                    onPressed: () {
                      _medSearchController.clear();
                      setState(() {
                        _medCatalogSearch = '';
                        _medCatalogCurrentPage = 0;
                      });
                      _loadMedicationCatalog();
                    },
                  )
                : null,
          ),
      onChanged: (v) {
        setState(() {
          _medCatalogSearch = v;
          _medCatalogCurrentPage = 0;
        });
      },
      onSubmitted: (_) {
        setState(() {});
      },
    );
  }

  Widget _buildMedStatChip(
    IconData icon,
    Color color,
    String filterKey,
    String displayLabel,
    String count,
  ) {
    final isSelected = _selectedMedCategoryFilter == filterKey;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () {
        setState(() {
          _selectedMedCategoryFilter = filterKey;
          _medCatalogCurrentPage = 0;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected ? color : color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color : color.withValues(alpha: 0.25),
            width: isSelected ? 1.5 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.25),
                    blurRadius: 4,
                    offset: const Offset(0, 1.5),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: isSelected ? Colors.white : color, size: 14),
            const SizedBox(width: 6),
            Text(
              displayLabel,
              style: TextStyle(
                fontSize: 12,
                color: isSelected ? Colors.white : color,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 1.5,
              ),
              decoration: BoxDecoration(
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.25)
                    : color,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                count,
                style: const TextStyle(
                  fontSize: 10,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMedCatalogError() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 48,
            color: AppTheme.dangerColor.withOpacity(0.6),
          ),
          const SizedBox(height: 12),
          Text(
            _medCatalogError ?? 'An error occurred',
            style: const TextStyle(color: AppTheme.textSecondaryColor),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _loadMedicationCatalog,
            style: AppTheme.primaryButton,
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildMedCatalogEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.medication_outlined,
            size: 56,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 16),
          Text(
            _medCatalogSearch.isNotEmpty
                ? '${context.tr('med_no_match', fallback: 'No medications match')} "$_medCatalogSearch"'
                : context.tr('med_empty', fallback: 'No medications in catalog yet'),
            style: TextStyle(
              fontSize: 15,
              color: Colors.grey.shade500,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.tr('med_click_add', fallback: 'Click "Add Medication" to add a new entry'),
            style: TextStyle(fontSize: 12, color: Colors.grey.shade400),
          ),
        ],
      ),
    );
  }

  Widget _buildMedCatalogDesktopTable(
    List<Map<String, dynamic>> items,
    int totalPages,
    int totalItems,
  ) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppTheme.borderColor),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            // Table Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: AppTheme.tableHeaderDecoration(context),
              child: Row(
                children: [
                  AppTheme.tableHeaderCell(
                    context: context,
                    label: '#  ${context.tr('medicine_name', fallback: 'Medication Name')}',
                    icon: Icons.medication_outlined,
                    flex: 4,
                  ),
                  AppTheme.tableHeaderCell(
                    context: context,
                    label: context.tr('med_category', fallback: 'Category'),
                    icon: Icons.category_outlined,
                    flex: 2,
                  ),
                  AppTheme.tableHeaderCell(
                    context: context,
                    label: context.tr('med_unit', fallback: 'Unit'),
                    icon: Icons.straighten_outlined,
                    flex: 2,
                  ),
                  AppTheme.tableHeaderCell(
                    context: context,
                    label: context.tr('med_stock_avail', fallback: 'Stock Availability'),
                    icon: Icons.inventory_2_outlined,
                    flex: 2,
                  ),
                  SizedBox(
                    width: 210,
                    child: AppTheme.tableHeaderCell(
                      context: context,
                      label: context.tr('med_actions', fallback: 'Actions'),
                      icon: Icons.settings_outlined,
                      flex: 0,
                      textAlign: TextAlign.center,
                      mainAxisAlignment: MainAxisAlignment.center,
                    ),
                  ),
                ],
              ),
            ),
            // Table Rows
            Expanded(
              child: ListView.separated(
                separatorBuilder: (_, __) =>
                    const Divider(height: 1, color: AppTheme.borderColor),
                itemCount: items.length,
                itemBuilder: (ctx, i) {
                  final med = items[i];
                  final itemIndex =
                      (i + 1) + (_medCatalogCurrentPage * _medCatalogItemsPerPage);
                  final category = med['category'] as String? ?? 'Medicine';
                  final catColor = category == 'Medicine'
                      ? AppTheme.primaryColor
                      : category == 'ICU Consumable'
                      ? const Color(0xFF7C3AED)
                      : const Color(0xFFF59E0B);
                  final stockQty = _medStockQty(med);
                  final threshold = _medThreshold(med);
                  final isOutOfStock = stockQty <= 0;
                  final isLowStock = stockQty > 0 && stockQty <= threshold;
                  final statusColor = isOutOfStock
                      ? AppTheme.dangerColor
                      : (isLowStock ? Colors.orange.shade800 : AppTheme.secondaryColor);
                  final statusLabel = isOutOfStock
                      ? context.tr('med_out_of_stock', fallback: 'Out of Stock')
                      : (isLowStock
                          ? 'Low Stock ($stockQty / Min $threshold)'
                          : '${context.tr('med_in_stock', fallback: 'In Stock')} ($stockQty)');
                  return Container(
                    color: i.isEven ? Colors.white : const Color(0xFFFAFBFC),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 4,
                          child: Row(
                            children: [
                              Text(
                                '$itemIndex. ',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  med['name'] as String? ?? '',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                    color: AppTheme.textPrimaryColor,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            category,
                            style: TextStyle(
                              fontSize: 13,
                              color: catColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Text(
                            med['default_unit'] as String? ?? '-',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.textSecondaryColor,
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: statusColor.withValues(alpha: 0.3),
                                ),
                              ),
                              child: Text(
                                statusLabel,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: statusColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 210,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                height: 28,
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: (isOutOfStock || isLowStock)
                                        ? Colors.orange.shade700
                                        : AppTheme.primaryColor,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                  ),
                                  onPressed: () => _showRestockMedicationDialog(med),
                                  icon: const Icon(Icons.add_box_outlined, size: 13),
                                  label: const Text('Restock', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                                ),
                              ),
                              const SizedBox(width: 4),
                              IconButton(
                                icon: const Icon(
                                  Icons.history_rounded,
                                  size: 18,
                                  color: AppTheme.textSecondaryColor,
                                ),
                                tooltip: 'Restock History',
                                padding: const EdgeInsets.all(4),
                                constraints: const BoxConstraints(),
                                onPressed: () => _showRestockHistoryDialog(med),
                              ),
                              const SizedBox(width: 4),
                              IconButton(
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: AppTheme.primaryColor,
                                ),
                                tooltip: 'Edit Medication',
                                padding: const EdgeInsets.all(4),
                                constraints: const BoxConstraints(),
                                onPressed: () =>
                                    _showEditMedicationDialog(med, false),
                              ),
                              const SizedBox(width: 4),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                  color: AppTheme.dangerColor,
                                ),
                                tooltip: 'Remove',
                                padding: const EdgeInsets.all(4),
                                constraints: const BoxConstraints(),
                                onPressed: () => _deleteMedication(med),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            if (totalPages > 1) ...[
              const Divider(height: 1, color: AppTheme.borderColor),
              _buildMedCatalogPaginationControls(totalPages, false),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMedCatalogMobileList(
    List<Map<String, dynamic>> items,
    int totalPages,
  ) {
    return Column(
      children: [
        Expanded(
          child: ListView.separated(
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemCount: items.length,
            itemBuilder: (ctx, i) {
              final med = items[i];
              final itemIndex =
                  (i + 1) + (_medCatalogCurrentPage * _medCatalogItemsPerPage);
              final isControlled = med['is_controlled'] == true;
              final category = med['category'] as String? ?? 'Medicine';
              final catColor = category == 'Medicine'
                  ? AppTheme.primaryColor
                  : category == 'ICU Consumable'
                  ? const Color(0xFF7C3AED)
                  : const Color(0xFFF59E0B);
              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.borderColor),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$itemIndex',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            med['name'] as String? ?? '',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              Text(
                                category,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: catColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  med['default_unit'] as String? ?? '-',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.textSecondaryColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (isControlled)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.dangerColor.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.lock_outline,
                                        size: 11,
                                        color: AppTheme.dangerColor,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        'Controlled',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: AppTheme.dangerColor,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              Builder(
                                builder: (_) {
                                  final stockQty = _medStockQty(med);
                                  final threshold = _medThreshold(med);
                                  final isOut = stockQty <= 0;
                                  final isLow = stockQty > 0 && stockQty <= threshold;
                                  final statusColor = isOut
                                      ? AppTheme.dangerColor
                                      : (isLow ? Colors.orange.shade800 : AppTheme.secondaryColor);
                                  final statusLabel = isOut
                                      ? 'Out of Stock'
                                      : (isLow ? 'Low Stock ($stockQty)' : 'In Stock ($stockQty)');
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: statusColor.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: statusColor.withValues(alpha: 0.3),
                                      ),
                                    ),
                                    child: Text(
                                      statusLabel,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: statusColor,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.add_box_outlined,
                            size: 18,
                            color: Colors.orange,
                          ),
                          tooltip: 'Restock',
                          onPressed: () => _showRestockMedicationDialog(med),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.history_rounded,
                            size: 18,
                            color: AppTheme.textSecondaryColor,
                          ),
                          tooltip: 'Restock History',
                          onPressed: () => _showRestockHistoryDialog(med),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.edit_outlined,
                            size: 18,
                            color: AppTheme.primaryColor,
                          ),
                          tooltip: 'Edit Medication',
                          onPressed: () => _showEditMedicationDialog(med, true),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: AppTheme.dangerColor,
                          ),
                          tooltip: 'Remove',
                          onPressed: () => _deleteMedication(med),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        if (totalPages > 1) ...[
          const Divider(height: 1, color: AppTheme.borderColor),
          _buildMedCatalogPaginationControls(totalPages, true),
        ],
      ],
    );
  }

  Widget _buildMedCatalogPaginationControls(int totalPages, bool isMobile) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 20,
        vertical: isMobile ? 10 : 12,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              context.pageOfTotal(_medCatalogCurrentPage + 1, totalPages),
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondaryColor,
                fontWeight: FontWeight.w500,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton(
                onPressed: _medCatalogCurrentPage > 0
                    ? () => setState(() => _medCatalogCurrentPage--)
                    : null,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(64, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  side: BorderSide(
                    color: _medCatalogCurrentPage > 0
                        ? AppTheme.primaryColor
                        : AppTheme.borderColor,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.chevron_left, size: 16),
                    Text(context.tr('previous'), style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              OutlinedButton(
                onPressed: _medCatalogCurrentPage < totalPages - 1
                    ? () => setState(() => _medCatalogCurrentPage++)
                    : null,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(64, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  side: BorderSide(
                    color: _medCatalogCurrentPage < totalPages - 1
                        ? AppTheme.primaryColor
                        : AppTheme.borderColor,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(context.tr('next'), style: const TextStyle(fontSize: 12)),
                    const Icon(Icons.chevron_right, size: 16),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // HOME VISIT PROCEDURES & CONSUMABLES MANAGEMENT
  // ─────────────────────────────────────────────────────────────────────────

  List<ProcedureMasterModel> _hvProceduresMaster = [];
  List<Map<String, dynamic>> _hvConsumablesMasterList = [];
  final Set<int> _expandedProcedureIds = <int>{};
  bool _isHVConsumableLoading = false;
  String? _hvConsumableError;
  String _hvConsumableSearch = '';
  int _hvCatalogSelectedTab = 0;
  final TextEditingController _hvSearchController = TextEditingController();

  List<Map<String, dynamic>> _hvKitItemsMasterList = [];
  bool _isHVKitItemsLoading = false;
  String? _hvKitItemsError;
  String _hvKitItemsSearch = '';
  String _selectedHVCatalogCategoryFilter = 'Total Master Items';
  final TextEditingController _hvKitItemsSearchController =
      TextEditingController();

  Future<void> _loadHomeVisitKitItemsCatalog() async {
    if (!mounted) return;
    setState(() {
      _isHVKitItemsLoading = true;
      _hvKitItemsError = null;
    });
    try {
      final service = HomeVisitService();
      final items = await service.fetchKitItemsMaster();
      items.sort(
        (a, b) => (int.tryParse(b['id']?.toString() ?? '0') ?? 0).compareTo(
          int.tryParse(a['id']?.toString() ?? '0') ?? 0,
        ),
      );

      if (mounted) {
        setState(() {
          _hvKitItemsMasterList = items;
          _isHVKitItemsLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _hvKitItemsError = e.toString().replaceFirst('Exception: ', '');
          _isHVKitItemsLoading = false;
        });
      }
    }
  }

  Future<void> _loadHomeVisitConsumablesCatalog() async {
    if (!mounted) return;
    setState(() {
      _isHVConsumableLoading = true;
      _hvConsumableError = null;
    });
    try {
      final service = HomeVisitService();
      final procedures = await service.fetchProceduresMaster();
      final consumables = await service.fetchConsumablesMaster();

      procedures.sort((a, b) => b.id.compareTo(a.id));

      if (mounted) {
        setState(() {
          _hvProceduresMaster = procedures;
          _hvConsumablesMasterList = consumables;
          _isHVConsumableLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _hvConsumableError = e.toString().replaceFirst('Exception: ', '');
          _isHVConsumableLoading = false;
        });
      }
    }
  }

  // Modal Dialog: Add New Procedure with Mapped Consumable Items
  Future<void> _showAddProcedureDialog(bool isMobile) async {
    if (_hvConsumablesMasterList.isEmpty) {
      try {
        final list = await HomeVisitService().fetchConsumablesMaster();
        if (mounted) setState(() => _hvConsumablesMasterList = list);
      } catch (_) {}
    }

    final formKey = GlobalKey<FormState>();
    final procNameCtrl = TextEditingController();
    final procChargeCtrl = TextEditingController(text: '0.00');

    // Dynamic list of consumables to attach
    final List<Map<String, dynamic>> itemsList = [];
    bool isSaving = false;

    void addConsumableRow(StateSetter setD) {
      setD(() {
        itemsList.add({
          'id': 'proc_row_${DateTime.now().microsecondsSinceEpoch}',
          'name_ctrl': TextEditingController(),
          'unit': 'Pc',
          'price_ctrl': TextEditingController(text: '0.00'),
          'qty_ctrl': TextEditingController(text: '1'),
        });
      });
    }

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setD) {
          final mediaQuery = MediaQuery.of(dialogCtx);
          return Dialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            insetPadding: EdgeInsets.symmetric(
              horizontal: isMobile ? 16 : 32,
              vertical: 24,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 600,
                maxHeight: mediaQuery.size.height * (isMobile ? 0.9 : 0.85),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Dialog Header ──
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.medical_services_outlined,
                            color: AppTheme.primaryColor,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Add Procedure & Mapped Consumables',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),

                  // ── Dialog Body ──
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                        key: formKey,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Section 1: Procedure Details
                            const Text(
                              'PROCEDURE DETAILS',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryColor,
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'Procedure Name ',
                                    style: TextStyle(
                                      color: Colors.grey.shade700,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const TextSpan(
                                    text: '*',
                                    style: TextStyle(
                                      color: AppTheme.logoRed,
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: procNameCtrl,
                              maxLength: 150,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'[a-zA-Z0-9\s\-\(\)]'),
                                ),
                              ],
                              decoration: AppTheme.standardInputDecoration(
                                label: null,
                                prefixIcon: Icons.healing_outlined,
                                hintText:
                                    'e.g. Tracheostomy Care, Wound Dressing',
                              ).copyWith(counterText: ''),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty)
                                  return 'Procedure name is required';
                                if (v.trim().length < 3)
                                  return 'Min 3 characters required';
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),

                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: 'Procedure Service Charge (₹) ',
                                    style: TextStyle(
                                      color: Colors.grey.shade700,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const TextSpan(
                                    text: '*',
                                    style: TextStyle(
                                      color: AppTheme.logoRed,
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: procChargeCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d*\.?\d{0,2}'),
                                ),
                                LengthLimitingTextInputFormatter(10),
                              ],
                              decoration: AppTheme.standardInputDecoration(
                                label: null,
                                prefixIcon: Icons.currency_rupee,
                                hintText: '0.00',
                              ).copyWith(counterText: ''),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return 'Procedure service charge is required';
                                }
                                final clean = v.trim();
                                if (clean.length > 10) {
                                  return 'Charge cannot exceed 10 characters';
                                }
                                final val = double.tryParse(clean);
                                if (val == null || val < 0) {
                                  return 'Enter a valid non-negative amount';
                                }
                                if (!RegExp(
                                  r'^\d+(\.\d{1,2})?$',
                                ).hasMatch(clean)) {
                                  return 'Decimal value cannot exceed 2 decimal places';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 20),

                            // Section 2: Consumables Mapped to Procedure
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                const Text(
                                  'MAPPED CONSUMABLE ITEMS',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.secondaryColor,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: () => addConsumableRow(setD),
                                  icon: const Icon(
                                    Icons.add_circle_outline,
                                    size: 16,
                                    color: AppTheme.secondaryColor,
                                  ),
                                  label: const Text(
                                    'Add Consumable',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.secondaryColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Define items automatically required & deducted per procedure execution:',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 10),

                            if (itemsList.isEmpty)
                              Container(
                                padding: const EdgeInsets.all(16),
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppTheme.borderColor,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.info_outline,
                                      size: 18,
                                      color: Colors.grey.shade500,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        'No consumables mapped yet. Click "Add Consumable" above to attach items.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Column(
                                children: itemsList.asMap().entries.map((
                                  entry,
                                ) {
                                  final idx = entry.key;
                                  final row = entry.value;
                                  final rowId =
                                      row['id']?.toString() ?? 'row_$idx';
                                  final nameCtrl =
                                      row['name_ctrl'] as TextEditingController;
                                  final priceCtrl =
                                      row['price_ctrl']
                                          as TextEditingController;
                                  final qtyCtrl =
                                      row['qty_ctrl'] as TextEditingController;

                                  return Container(
                                    key: ValueKey(rowId),
                                    margin: const EdgeInsets.only(bottom: 12),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: AppTheme.borderColor,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              'Item #${idx + 1}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                                color:
                                                    AppTheme.textPrimaryColor,
                                              ),
                                            ),
                                            const Spacer(),
                                            IconButton(
                                              icon: const Icon(
                                                Icons.delete_outline,
                                                size: 18,
                                                color: AppTheme.logoRed,
                                              ),
                                              padding: EdgeInsets.zero,
                                              constraints:
                                                  const BoxConstraints(),
                                              onPressed: () {
                                                setD(
                                                  () => itemsList.removeAt(idx),
                                                );
                                              },
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        // Consumable Item Name Dropdown / Searchable Input
                                        CustomDropdownSearch(
                                          key: ValueKey('name_$rowId'),
                                          label: 'Consumable Item',
                                          requiredMark: true,
                                          hint:
                                              'Select or type consumable item name',
                                          value: nameCtrl.text.isEmpty
                                              ? null
                                              : nameCtrl.text,
                                          maxLength: 60,
                                          inputFormatters: [
                                            FilteringTextInputFormatter.allow(
                                              RegExp(r'[a-zA-Z0-9\s]'),
                                            ),
                                            LengthLimitingTextInputFormatter(60),
                                          ],
                                          dropdownItems:
                                              _hvConsumablesMasterList
                                                  .map(
                                                    (c) =>
                                                        c['name']?.toString() ??
                                                        '',
                                                  )
                                                  .where((n) => n.isNotEmpty)
                                                  .toSet()
                                                  .toList(),
                                          allowFreeText: true,
                                          onChanged: (val) {
                                            if (val != null) {
                                              setD(() {
                                                nameCtrl.text = val;
                                                // Auto-fill unit & unit_price if item matches master list
                                                final matched =
                                                    _hvConsumablesMasterList
                                                        .firstWhere(
                                                          (c) =>
                                                              (c['name']
                                                                      ?.toString()
                                                                      .toLowerCase() ??
                                                                  '') ==
                                                              val.toLowerCase(),
                                                          orElse: () => {},
                                                        );
                                                if (matched.isNotEmpty) {
                                                  row['is_master'] = true;
                                                  row['unit'] =
                                                      matched['unit']
                                                          ?.toString() ??
                                                      'Pc';
                                                  priceCtrl.text =
                                                      (double.tryParse(
                                                                matched['unit_price']
                                                                        ?.toString() ??
                                                                    '0',
                                                              ) ??
                                                              0.0)
                                                          .toStringAsFixed(2);
                                                } else {
                                                  row['is_master'] = false;
                                                }
                                              });
                                            }
                                          },
                                          validator: (v) {
                                            if (v == null || v.trim().isEmpty) {
                                              return 'Consumable item name is required';
                                            }
                                            final clean = v.trim();
                                            if (clean.length < 2) {
                                              return 'Min 2 characters required';
                                            }
                                            if (clean.length > 60) {
                                              return 'Consumable item name cannot exceed 60 characters';
                                            }
                                            if (!RegExp(r'[a-zA-Z]').hasMatch(clean)) {
                                              return 'Consumable item name must contain alphabetical characters';
                                            }
                                            if (!RegExp(r'^[a-zA-Z0-9\s.,/#\-\(\):;%+]+$').hasMatch(clean)) {
                                              return 'Special characters are not allowed in consumable item name';
                                            }
                                            final cleanLower = clean.toLowerCase();
                                            final duplicateCount = itemsList
                                                .where((r) {
                                                  final ctrl =
                                                      r['name_ctrl']
                                                          as TextEditingController;
                                                  return ctrl.text
                                                          .trim()
                                                          .toLowerCase() ==
                                                      cleanLower;
                                                })
                                                .length;
                                            if (duplicateCount > 1) {
                                              return 'Duplicate consumable item in procedure';
                                            }
                                            return null;
                                          },
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            // Unit Dropdown
                                            Expanded(
                                              flex: 2,
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Unit',
                                                    style: TextStyle(
                                                      fontFamily: 'Manrope',
                                                      color:
                                                          Colors.grey.shade700,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  DropdownButtonFormField<
                                                    String
                                                  >(
                                                    value:
                                                        (row['unit']
                                                            as String?) ??
                                                        'Pc',
                                                    isExpanded: true,
                                                    decoration:
                                                        AppTheme.standardInputDecoration(
                                                          label: null,
                                                        ).copyWith(
                                                          contentPadding:
                                                              const EdgeInsets.symmetric(
                                                                horizontal: 12,
                                                                vertical: 10,
                                                              ),
                                                          fillColor:
                                                              row['is_master'] ==
                                                                  true
                                                              ? const Color(
                                                                  0xFFF1F5F9,
                                                                )
                                                              : Colors.white,
                                                        ),
                                                    items:
                                                        const [
                                                              'Pc',
                                                              'Pair',
                                                              'Pack',
                                                              'Roll',
                                                              'Vial',
                                                              'Box',
                                                              'Strip',
                                                              'ml',
                                                            ]
                                                            .map(
                                                              (
                                                                u,
                                                              ) => DropdownMenuItem(
                                                                value: u,
                                                                child: Text(
                                                                  u,
                                                                  style:
                                                                      const TextStyle(
                                                                        fontSize:
                                                                            13,
                                                                      ),
                                                                ),
                                                              ),
                                                            )
                                                            .toList(),
                                                    onChanged:
                                                        row['is_master'] == true
                                                        ? null
                                                        : (newU) {
                                                            if (newU != null) {
                                                              setD(
                                                                () =>
                                                                    row['unit'] =
                                                                        newU,
                                                              );
                                                            }
                                                          },
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            // Price
                                            Expanded(
                                              flex: 2,
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Price (₹)',
                                                    style: TextStyle(
                                                      fontFamily: 'Manrope',
                                                      color:
                                                          Colors.grey.shade700,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  MouseRegion(
                                                    cursor:
                                                        row['is_master'] == true
                                                        ? SystemMouseCursors
                                                              .forbidden
                                                        : SystemMouseCursors
                                                              .text,
                                                    child: TextFormField(
                                                      controller: priceCtrl,
                                                      readOnly:
                                                          row['is_master'] ==
                                                          true,
                                                      showCursor:
                                                          row['is_master'] !=
                                                          true,
                                                      canRequestFocus:
                                                          row['is_master'] !=
                                                          true,
                                                      keyboardType:
                                                          const TextInputType.numberWithOptions(
                                                            decimal: true,
                                                          ),
                                                      inputFormatters: [
                                                        FilteringTextInputFormatter.allow(
                                                          RegExp(
                                                            r'^\d*\.?\d{0,2}',
                                                          ),
                                                        ),
                                                        LengthLimitingTextInputFormatter(
                                                          10,
                                                        ),
                                                      ],
                                                      decoration:
                                                          AppTheme.standardInputDecoration(
                                                            label: null,
                                                            prefixIcon: Icons
                                                                .currency_rupee,
                                                            suffixIcon:
                                                                row['is_master'] ==
                                                                    true
                                                                ? Tooltip(
                                                                    message:
                                                                        'Price locked to Master Catalog',
                                                                    child: Icon(
                                                                      Icons
                                                                          .lock_outline,
                                                                      size: 16,
                                                                      color: Colors
                                                                          .grey
                                                                          .shade600,
                                                                    ),
                                                                  )
                                                                : null,
                                                            hintText:
                                                                row['is_master'] ==
                                                                    true
                                                                ? 'Locked'
                                                                : 'Unit Price',
                                                          ).copyWith(
                                                            fillColor:
                                                                row['is_master'] ==
                                                                    true
                                                                ? const Color(
                                                                    0xFFF1F5F9,
                                                                  )
                                                                : Colors.white,
                                                            counterText: '',
                                                          ),
                                                      validator: (v) {
                                                        if (v == null ||
                                                            v.trim().isEmpty) {
                                                          return 'Required';
                                                        }
                                                        final clean = v.trim();
                                                        if (clean.length > 10) {
                                                          return 'Max 10 chars';
                                                        }
                                                        final val =
                                                            double.tryParse(
                                                              clean,
                                                            );
                                                        if (val == null ||
                                                            val < 0) {
                                                          return 'Invalid';
                                                        }
                                                        if (!RegExp(
                                                          r'^\d+(\.\d{1,2})?$',
                                                        ).hasMatch(clean)) {
                                                          return 'Invalid';
                                                        }
                                                        if (!RegExp(
                                                          r'^\d+(\.\d{1,2})?$',
                                                        ).hasMatch(clean)) {
                                                          return 'Max 2 decimals';
                                                        }
                                                        return null;
                                                      },
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            // Qty per procedure
                                            Expanded(
                                              flex: 2,
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Qty/Proc',
                                                    style: TextStyle(
                                                      fontFamily: 'Manrope',
                                                      color:
                                                          Colors.grey.shade700,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  TextFormField(
                                                    controller: qtyCtrl,
                                                    keyboardType:
                                                        TextInputType.number,
                                                    inputFormatters: [
                                                      FilteringTextInputFormatter
                                                          .digitsOnly,
                                                      LengthLimitingTextInputFormatter(
                                                        5,
                                                      ),
                                                    ],
                                                    decoration:
                                                        AppTheme.standardInputDecoration(
                                                          label: null,
                                                          prefixIcon:
                                                              Icons.numbers,
                                                          hintText: 'Qty',
                                                        ),
                                                    validator: (v) {
                                                      if (v == null ||
                                                          v.trim().isEmpty) {
                                                        return 'Required';
                                                      }
                                                      final val = int.tryParse(
                                                        v.trim(),
                                                      );
                                                      if (val == null ||
                                                          val <= 0) {
                                                        return '> 0';
                                                      }
                                                      if (v.trim().length > 5) {
                                                        return 'Max 5 digits';
                                                      }
                                                      return null;
                                                    },
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // ── Dialog Actions ──
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          style: AppTheme.cancelButton,
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: isSaving
                              ? null
                              : () async {
                                  if (!formKey.currentState!.validate()) return;
                                  final seenNames = <String>{};
                                  for (final row in itemsList) {
                                    final cName =
                                        (row['name_ctrl']
                                                as TextEditingController)
                                            .text
                                            .trim()
                                            .toLowerCase();
                                    if (cName.isNotEmpty) {
                                      if (seenNames.contains(cName)) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Duplicate consumable item "${(row['name_ctrl'] as TextEditingController).text.trim()}" in procedure mapping. Redundant items are not allowed.',
                                            ),
                                            backgroundColor:
                                                AppTheme.dangerColor,
                                          ),
                                        );
                                        return;
                                      }
                                      seenNames.add(cName);
                                    }
                                  }
                                  setD(() => isSaving = true);
                                  try {
                                    final mappedItems = itemsList.map((row) {
                                      return {
                                        'consumable_name':
                                            (row['name_ctrl']
                                                    as TextEditingController)
                                                .text
                                                .trim(),
                                        'unit': row['unit'],
                                        'unit_price':
                                            double.tryParse(
                                              (row['price_ctrl']
                                                      as TextEditingController)
                                                  .text
                                                  .trim(),
                                            ) ??
                                            0.0,
                                        'qty_per_procedure':
                                            int.tryParse(
                                              (row['qty_ctrl']
                                                      as TextEditingController)
                                                  .text
                                                  .trim(),
                                            ) ??
                                            1,
                                      };
                                    }).toList();

                                    await HomeVisitService()
                                        .createProcedureMaster({
                                          'name': procNameCtrl.text.trim(),
                                          'procedure_charge':
                                              double.tryParse(
                                                procChargeCtrl.text.trim(),
                                              ) ??
                                              0.0,
                                          'items': mappedItems,
                                        });

                                    if (mounted) Navigator.pop(ctx, true);
                                    if (mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: const Text(
                                            'Procedure and mapped consumables saved successfully',
                                          ),
                                          backgroundColor:
                                              Colors.green.shade600,
                                        ),
                                      );
                                    }
                                  } catch (e) {
                                    setD(() => isSaving = false);
                                    if (mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            e.toString().replaceFirst(
                                              'Exception: ',
                                              '',
                                            ),
                                          ),
                                          backgroundColor: AppTheme.dangerColor,
                                        ),
                                      );
                                    }
                                  }
                                },
                          style: AppTheme.primaryButton,
                          child: isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Save Procedure'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (result == true) _loadHomeVisitConsumablesCatalog();
  }

  // Modal Dialog: Edit Procedure Master
  Future<void> _showEditProcedureDialog(
    ProcedureMasterModel proc,
    bool isMobile,
  ) async {
    final formKey = GlobalKey<FormState>();
    final procNameCtrl = TextEditingController(text: proc.name);
    procNameCtrl.selection = TextSelection.fromPosition(
      TextPosition(offset: procNameCtrl.text.length),
    );
    final procChargeCtrl = TextEditingController(
      text: proc.procedureCharge.toStringAsFixed(2),
    );
    bool isSaving = false;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setD) {
          return AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.edit_note_outlined,
                    color: AppTheme.primaryColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Edit Procedure',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppTheme.textPrimaryColor,
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: isMobile ? double.infinity : 480,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: 'Procedure Name ',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const TextSpan(
                              text: '*',
                              style: TextStyle(
                                color: AppTheme.logoRed,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: procNameCtrl,
                        keyboardType: TextInputType.text,
                        autofocus: true,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[a-zA-Z0-9\s.,/#\-\(\):;%+]'),
                          ),
                          LengthLimitingTextInputFormatter(80),
                        ],
                        decoration: AppTheme.standardInputDecoration(
                          label: null,
                          prefixIcon: Icons.medical_services_outlined,
                          hintText:
                              'e.g. Catheterization, Wound Dressing, IV Infusion',
                        ).copyWith(counterText: ''),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Procedure name is required';
                          }
                          final clean = v.trim();
                          if (clean.length < 2) {
                            return 'Min 2 characters required';
                          }
                          if (!RegExp(r'[a-zA-Z]').hasMatch(clean)) {
                            return 'Must contain alphabetical characters';
                          }
                          final isDuplicate = _hvProceduresMaster.any(
                            (p) =>
                                p.id != proc.id &&
                                p.name.trim().toLowerCase() ==
                                    clean.toLowerCase(),
                          );
                          if (isDuplicate) {
                            return 'A procedure with this name already exists';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: 'Procedure Service Charge (₹) ',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const TextSpan(
                              text: '*',
                              style: TextStyle(
                                color: AppTheme.logoRed,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: procChargeCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d{0,2}'),
                          ),
                          LengthLimitingTextInputFormatter(10),
                        ],
                        decoration: AppTheme.standardInputDecoration(
                          label: null,
                          prefixIcon: Icons.currency_rupee,
                          hintText: '0.00',
                        ).copyWith(counterText: ''),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Procedure service charge is required';
                          }
                          final clean = v.trim();
                          if (clean.length > 10) {
                            return 'Charge cannot exceed 10 characters';
                          }
                          final val = double.tryParse(clean);
                          if (val == null || val < 0) {
                            return 'Enter a valid non-negative amount';
                          }
                          if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(clean)) {
                            return 'Decimal value cannot exceed 2 decimal places';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                style: AppTheme.cancelButton,
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: isSaving
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setD(() => isSaving = true);
                        try {
                          await HomeVisitService().updateProcedureMaster(
                            proc.id,
                            {
                              'name': procNameCtrl.text.trim(),
                              'procedure_charge':
                                  double.tryParse(procChargeCtrl.text.trim()) ??
                                  0.0,
                            },
                          );

                          if (mounted) Navigator.pop(ctx, true);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Procedure "${procNameCtrl.text.trim()}" updated successfully',
                                ),
                                backgroundColor: Colors.green.shade600,
                              ),
                            );
                          }
                        } catch (e) {
                          setD(() => isSaving = false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  e.toString().replaceFirst('Exception: ', ''),
                                ),
                                backgroundColor: AppTheme.dangerColor,
                              ),
                            );
                          }
                        }
                      },
                style: AppTheme.primaryButton,
                child: isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Update Procedure'),
              ),
            ],
          );
        },
      ),
    );

    if (result == true) _loadHomeVisitConsumablesCatalog();
  }

  // Modal Dialog: Add Consumable Item to Existing Procedure
  Future<void> _showAddConsumableToProcedureDialog(
    ProcedureMasterModel proc,
    bool isMobile,
  ) async {
    if (_hvConsumablesMasterList.isEmpty) {
      try {
        final list = await HomeVisitService().fetchConsumablesMaster();
        if (mounted) setState(() => _hvConsumablesMasterList = list);
      } catch (_) {}
    }

    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController(text: '0.00');
    final qtyCtrl = TextEditingController(text: '1');
    String selectedUnit = 'Pc';
    bool isMasterItem = false;
    bool isSaving = false;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setD) {
          return AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.secondaryColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.add_shopping_cart,
                    color: AppTheme.secondaryColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Add Consumable to "${proc.name}"',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppTheme.textPrimaryColor,
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: isMobile ? double.infinity : 440,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CustomDropdownSearch(
                        label: 'Consumable Item Name',
                        requiredMark: true,
                        hint: 'Select or type consumable item name',
                        value: nameCtrl.text.isEmpty ? null : nameCtrl.text,
                        maxLength: 60,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[a-zA-Z0-9\s]'),
                          ),
                          LengthLimitingTextInputFormatter(60),
                        ],
                        dropdownItems: _hvConsumablesMasterList
                            .map((c) => c['name']?.toString() ?? '')
                            .where((n) => n.isNotEmpty)
                            .toSet()
                            .toList(),
                        allowFreeText: true,
                        onChanged: (val) {
                          if (val != null) {
                            setD(() {
                              nameCtrl.text = val;
                              final matched = _hvConsumablesMasterList
                                  .firstWhere(
                                    (c) =>
                                        (c['name']?.toString().toLowerCase() ??
                                            '') ==
                                        val.toLowerCase(),
                                    orElse: () => {},
                                  );
                              if (matched.isNotEmpty) {
                                isMasterItem = true;
                                selectedUnit =
                                    matched['unit']?.toString() ?? 'Pc';
                                priceCtrl.text =
                                    (double.tryParse(
                                              matched['unit_price']
                                                      ?.toString() ??
                                                  '0',
                                            ) ??
                                            0.0)
                                        .toStringAsFixed(2);
                              } else {
                                isMasterItem = false;
                              }
                            });
                          }
                        },
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Consumable item name is required';
                          }
                          final clean = v.trim();
                          if (clean.length < 2) {
                            return 'Min 2 characters required';
                          }
                          if (clean.length > 60) {
                            return 'Consumable item name cannot exceed 60 characters';
                          }
                          if (!RegExp(r'[a-zA-Z]').hasMatch(clean)) {
                            return 'Consumable item name must contain alphabetical characters';
                          }
                          if (!RegExp(r'^[a-zA-Z0-9\s.,/#\-\(\):;%+]+$').hasMatch(clean)) {
                            return 'Special characters are not allowed in consumable item name';
                          }
                          final cleanLower = clean.toLowerCase();
                          final alreadyMapped = proc.mappedConsumables.any(
                            (c) =>
                                c.consumableName.trim().toLowerCase() == cleanLower,
                          );
                          if (alreadyMapped) {
                            return 'Item is already mapped to this procedure';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      Row(
                        children: [
                          Expanded(
                            child: CustomDropdownSearch(
                              label: 'Unit',
                              requiredMark: true,
                              hint: 'Select Unit',
                              value: selectedUnit,
                              isEnabled: !isMasterItem,
                              dropdownItems: const [
                                'Pc',
                                'Pair',
                                'Pack',
                                'Roll',
                                'Vial',
                                'Box',
                                'Strip',
                                'ml',
                              ],
                              onChanged: (v) {
                                if (v != null) setD(() => selectedUnit = v);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: 'Unit Price (₹) ',
                                        style: TextStyle(
                                          color: Colors.grey.shade700,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const TextSpan(
                                        text: '*',
                                        style: TextStyle(
                                          color: AppTheme.logoRed,
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 6),
                                MouseRegion(
                                  cursor: isMasterItem
                                      ? SystemMouseCursors.forbidden
                                      : SystemMouseCursors.text,
                                  child: TextFormField(
                                    controller: priceCtrl,
                                    readOnly: isMasterItem,
                                    showCursor: !isMasterItem,
                                    canRequestFocus: !isMasterItem,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    inputFormatters: [
                                      FilteringTextInputFormatter.allow(
                                        RegExp(r'^\d*\.?\d{0,2}'),
                                      ),
                                      LengthLimitingTextInputFormatter(10),
                                    ],
                                    decoration:
                                        AppTheme.standardInputDecoration(
                                          label: null,
                                          prefixIcon: Icons.currency_rupee,
                                          suffixIcon: isMasterItem
                                              ? Tooltip(
                                                  message:
                                                      'Price locked to Master Catalog',
                                                  child: Icon(
                                                    Icons.lock_outline,
                                                    size: 16,
                                                    color: Colors.grey.shade600,
                                                  ),
                                                )
                                              : null,
                                          hintText: isMasterItem
                                              ? 'Locked'
                                              : '0.00',
                                        ).copyWith(
                                          fillColor: isMasterItem
                                              ? const Color(0xFFF1F5F9)
                                              : Colors.white,
                                          counterText: '',
                                        ),
                                    validator: (v) {
                                      if (v == null || v.trim().isEmpty) {
                                        return 'Unit price is required';
                                      }
                                      final clean = v.trim();
                                      if (clean.length > 10) {
                                        return 'Price cannot exceed 10 characters';
                                      }
                                      final val = double.tryParse(clean);
                                      if (val == null || val < 0) {
                                        return 'Enter a valid non-negative amount';
                                      }
                                      if (!RegExp(
                                        r'^\d+(\.\d{1,2})?$',
                                      ).hasMatch(clean)) {
                                        return 'Decimal value cannot exceed 2 decimal places';
                                      }
                                      return null;
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: 'Quantity per Procedure Execution ',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const TextSpan(
                              text: '*',
                              style: TextStyle(
                                color: AppTheme.logoRed,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(5),
                        ],
                        decoration: AppTheme.standardInputDecoration(
                          label: null,
                          prefixIcon: Icons.numbers,
                          hintText: 'e.g. 1',
                        ).copyWith(counterText: ''),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Quantity is required';
                          }
                          final val = int.tryParse(v.trim());
                          if (val == null || val <= 0) {
                            return 'Quantity must be greater than 0';
                          }
                          if (v.trim().length > 5) {
                            return 'Max 5 digits';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                style: AppTheme.cancelButton,
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: isSaving
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setD(() => isSaving = true);
                        try {
                          await HomeVisitService().addConsumableToProcedure(
                            proc.id,
                            {
                              'consumable_name': nameCtrl.text.trim(),
                              'unit': selectedUnit,
                              'unit_price':
                                  double.tryParse(priceCtrl.text.trim()) ?? 0.0,
                              'qty_per_procedure':
                                  int.tryParse(qtyCtrl.text.trim()) ?? 1,
                            },
                          );

                          if (mounted) Navigator.pop(ctx, true);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Consumable mapped to "${proc.name}" successfully',
                                ),
                                backgroundColor: Colors.green.shade600,
                              ),
                            );
                          }
                        } catch (e) {
                          setD(() => isSaving = false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  e.toString().replaceFirst('Exception: ', ''),
                                ),
                                backgroundColor: AppTheme.dangerColor,
                              ),
                            );
                          }
                        }
                      },
                style: AppTheme.primaryButton,
                child: isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Map Consumable'),
              ),
            ],
          );
        },
      ),
    );

    if (result == true) _loadHomeVisitConsumablesCatalog();
  }

  // Remove Procedure Master
  Future<void> _deleteProcedureMaster(ProcedureMasterModel proc) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text(
          'Remove Procedure',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: SizedBox(
          width: 440,
          child: RichText(
            softWrap: true,
            text: TextSpan(
              style: const TextStyle(
                color: AppTheme.textPrimaryColor,
                fontSize: 14,
                height: 1.5,
              ),
              children: [
                const TextSpan(text: 'Are you sure you want to remove '),
                TextSpan(
                  text: '"${proc.name}"',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const TextSpan(
                  text: ' from the procedure catalog? This cannot be undone.',
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: AppTheme.cancelButton,
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: AppTheme.dangerButton,
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    try {
      await HomeVisitService().deleteProcedureMaster(proc.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Procedure "${proc.name}" removed'),
            backgroundColor: Colors.green.shade600,
          ),
        );
        _loadHomeVisitConsumablesCatalog();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
      }
    }
  }

  // Remove Consumable Mapping from Procedure
  Future<void> _removeConsumableMapping(
    ProcedureMasterModel proc,
    ProcedureConsumableMappingModel item,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text(
          'Remove Consumable Item',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: SizedBox(
          width: 440,
          child: RichText(
            softWrap: true,
            text: TextSpan(
              style: const TextStyle(
                color: AppTheme.textPrimaryColor,
                fontSize: 14,
                height: 1.5,
              ),
              children: [
                const TextSpan(text: 'Remove '),
                TextSpan(
                  text: '"${item.consumableName}"',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                TextSpan(text: ' from procedure "${proc.name}"?'),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: AppTheme.cancelButton,
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: AppTheme.dangerButton,
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    try {
      await HomeVisitService().removeConsumableMapping(
        proc.id,
        item.consumableId,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '"${item.consumableName}" removed from "${proc.name}"',
            ),
            backgroundColor: Colors.green.shade600,
          ),
        );
        _loadHomeVisitConsumablesCatalog();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
      }
    }
  }

  // Modal Dialog: Add Standalone Consumable Item Master Directly
  Future<void> _showAddStandaloneConsumableDialog(bool isMobile) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final priceCtrl = TextEditingController(text: '0.00');
    String selectedUnit = 'Pc';
    bool isSaving = false;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setD) {
          return AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.secondaryColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.inventory_2_outlined,
                    color: AppTheme.secondaryColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Add Standalone Consumable Item',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppTheme.textPrimaryColor,
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: isMobile ? double.infinity : 440,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: 'Consumable Item Name ',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const TextSpan(
                              text: '*',
                              style: TextStyle(
                                color: AppTheme.logoRed,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: nameCtrl,
                        maxLength: 60,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[a-zA-Z0-9\s]'),
                          ),
                          LengthLimitingTextInputFormatter(60),
                        ],
                        decoration: AppTheme.standardInputDecoration(
                          label: null,
                          prefixIcon: Icons.home_repair_service_outlined,
                          hintText:
                              'e.g. Disposable Diaper L, Sterile Gauze Pack',
                        ).copyWith(counterText: ''),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Consumable item name is required';
                          }
                          final clean = v.trim();
                          if (clean.length < 2) {
                            return 'Min 2 characters required';
                          }
                          if (clean.length > 60) {
                            return 'Consumable item name cannot exceed 60 characters';
                          }
                          if (!RegExp(r'[a-zA-Z]').hasMatch(clean)) {
                            return 'Consumable item name must contain alphabetical characters';
                          }
                          if (!RegExp(r'^[a-zA-Z0-9\s.,/#\-\(\):;%+]+$').hasMatch(clean)) {
                            return 'Special characters are not allowed in consumable item name';
                          }
                          final cleanLower = clean.toLowerCase();
                          final alreadyExists = _hvConsumablesMasterList.any(
                            (c) =>
                                (c['name']?.toString().trim().toLowerCase() ??
                                    '') ==
                                cleanLower,
                          );
                          if (alreadyExists) {
                            return 'Consumable item already exists in catalog';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      Row(
                        children: [
                          Expanded(
                            child: CustomDropdownSearch(
                              label: 'Unit',
                              requiredMark: true,
                              hint: 'Select Unit',
                              value: selectedUnit,
                              dropdownItems: const [
                                'Pc',
                                'Pair',
                                'Pack',
                                'Roll',
                                'Vial',
                                'Box',
                                'Strip',
                                'ml',
                              ],
                              onChanged: (v) {
                                if (v != null) setD(() => selectedUnit = v);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: 'Unit Price (₹) ',
                                        style: TextStyle(
                                          color: Colors.grey.shade700,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const TextSpan(
                                        text: '*',
                                        style: TextStyle(
                                          color: AppTheme.logoRed,
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: priceCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                      RegExp(r'^\d*\.?\d{0,2}'),
                                    ),
                                    LengthLimitingTextInputFormatter(10),
                                  ],
                                  decoration: AppTheme.standardInputDecoration(
                                    label: null,
                                    prefixIcon: Icons.currency_rupee,
                                    hintText: '0.00',
                                  ).copyWith(counterText: ''),
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return 'Unit price is required';
                                    }
                                    final clean = v.trim();
                                    if (clean.length > 10) {
                                      return 'Price cannot exceed 10 characters';
                                    }
                                    final val = double.tryParse(clean);
                                    if (val == null || val < 0) {
                                      return 'Enter a valid non-negative amount';
                                    }
                                    if (!RegExp(
                                      r'^\d+(\.\d{1,2})?$',
                                    ).hasMatch(clean)) {
                                      return 'Decimal value cannot exceed 2 decimal places';
                                    }
                                    return null;
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                style: AppTheme.cancelButton,
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: isSaving
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setD(() => isSaving = true);
                        try {
                          await HomeVisitService().createConsumableMaster({
                            'name': nameCtrl.text.trim(),
                            'unit': selectedUnit,
                            'unit_price':
                                double.tryParse(priceCtrl.text.trim()) ?? 0.0,
                          });

                          if (mounted) Navigator.pop(ctx, true);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Consumable "${nameCtrl.text.trim()}" saved successfully',
                                ),
                                backgroundColor: Colors.green.shade600,
                              ),
                            );
                          }
                        } catch (e) {
                          setD(() => isSaving = false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  e.toString().replaceFirst('Exception: ', ''),
                                ),
                                backgroundColor: AppTheme.dangerColor,
                              ),
                            );
                          }
                        }
                      },
                style: AppTheme.primaryButton,
                child: isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Save Consumable'),
              ),
            ],
          );
        },
      ),
    );

    if (result == true) _loadHomeVisitConsumablesCatalog();
  }

  // Modal Dialog: Edit Standalone Consumable Item
  Future<void> _showEditStandaloneConsumableDialog(
    Map<String, dynamic> item,
    bool isMobile,
  ) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(
      text: item['name']?.toString() ?? '',
    );
    nameCtrl.selection = TextSelection.fromPosition(
      TextPosition(offset: nameCtrl.text.length),
    );
    final priceCtrl = TextEditingController(
      text: (double.tryParse(item['unit_price']?.toString() ?? '0') ?? 0.0)
          .toStringAsFixed(2),
    );
    String selectedUnit = item['unit']?.toString() ?? 'Pc';
    final itemId = int.tryParse(item['id']?.toString() ?? '0') ?? 0;
    bool isSaving = false;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setD) {
          return AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.edit_note_outlined,
                    color: AppTheme.primaryColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Edit Consumable Item',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppTheme.textPrimaryColor,
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: isMobile ? double.infinity : 440,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: 'Consumable Item Name ',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const TextSpan(
                              text: '*',
                              style: TextStyle(
                                color: AppTheme.logoRed,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: nameCtrl,
                        keyboardType: TextInputType.text,
                        autofocus: true,
                        maxLength: 60,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[a-zA-Z0-9\s]'),
                          ),
                          LengthLimitingTextInputFormatter(60),
                        ],
                        decoration: AppTheme.standardInputDecoration(
                          label: null,
                          prefixIcon: Icons.home_repair_service_outlined,
                          hintText:
                              'e.g. Disposable Diaper L, Sterile Gauze Pack',
                        ).copyWith(counterText: ''),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Consumable item name is required';
                          }
                          final clean = v.trim();
                          if (clean.length < 2) {
                            return 'Min 2 characters required';
                          }
                          if (clean.length > 60) {
                            return 'Consumable item name cannot exceed 60 characters';
                          }
                          if (!RegExp(r'[a-zA-Z]').hasMatch(clean)) {
                            return 'Consumable item name must contain alphabetical characters';
                          }
                          if (!RegExp(r'^[a-zA-Z0-9\s.,/#\-\(\):;%+]+$').hasMatch(clean)) {
                            return 'Special characters are not allowed in consumable item name';
                          }
                          final cleanLower = clean.toLowerCase();
                          final alreadyExists = _hvConsumablesMasterList.any(
                            (c) =>
                                (int.tryParse(c['id']?.toString() ?? '0') ??
                                        0) !=
                                    itemId &&
                                (c['name']?.toString().trim().toLowerCase() ??
                                        '') ==
                                    cleanLower,
                          );
                          if (alreadyExists) {
                            return 'Consumable item already exists in catalog';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      Row(
                        children: [
                          Expanded(
                            child: CustomDropdownSearch(
                              label: 'Unit',
                              requiredMark: true,
                              hint: 'Select Unit',
                              value: selectedUnit,
                              dropdownItems: const [
                                'Pc',
                                'Pair',
                                'Pack',
                                'Roll',
                                'Vial',
                                'Box',
                                'Strip',
                                'ml',
                              ],
                              onChanged: (v) {
                                if (v != null) setD(() => selectedUnit = v);
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: 'Unit Price (₹) ',
                                        style: TextStyle(
                                          color: Colors.grey.shade700,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const TextSpan(
                                        text: '*',
                                        style: TextStyle(
                                          color: AppTheme.logoRed,
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 6),
                                TextFormField(
                                  controller: priceCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                      RegExp(r'^\d*\.?\d{0,2}'),
                                    ),
                                    LengthLimitingTextInputFormatter(10),
                                  ],
                                  decoration: AppTheme.standardInputDecoration(
                                    label: null,
                                    prefixIcon: Icons.currency_rupee,
                                    hintText: '0.00',
                                  ).copyWith(counterText: ''),
                                  validator: (v) {
                                    if (v == null || v.trim().isEmpty) {
                                      return 'Unit price is required';
                                    }
                                    final clean = v.trim();
                                    if (clean.length > 10) {
                                      return 'Price cannot exceed 10 characters';
                                    }
                                    final val = double.tryParse(clean);
                                    if (val == null || val < 0) {
                                      return 'Enter a valid non-negative amount';
                                    }
                                    if (!RegExp(
                                      r'^\d+(\.\d{1,2})?$',
                                    ).hasMatch(clean)) {
                                      return 'Decimal value cannot exceed 2 decimal places';
                                    }
                                    return null;
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                style: AppTheme.cancelButton,
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: isSaving
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setD(() => isSaving = true);
                        try {
                          await HomeVisitService().updateConsumableMaster(
                            itemId,
                            {
                              'name': nameCtrl.text.trim(),
                              'unit': selectedUnit,
                              'unit_price':
                                  double.tryParse(priceCtrl.text.trim()) ?? 0.0,
                            },
                          );

                          if (mounted) Navigator.pop(ctx, true);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Consumable "${nameCtrl.text.trim()}" updated successfully',
                                ),
                                backgroundColor: Colors.green.shade600,
                              ),
                            );
                          }
                        } catch (e) {
                          setD(() => isSaving = false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  e.toString().replaceFirst('Exception: ', ''),
                                ),
                                backgroundColor: AppTheme.dangerColor,
                              ),
                            );
                          }
                        }
                      },
                style: AppTheme.primaryButton,
                child: isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Update Consumable'),
              ),
            ],
          );
        },
      ),
    );

    if (result == true) _loadHomeVisitConsumablesCatalog();
  }

  // Remove Standalone Consumable Item
  Future<void> _deleteConsumableMaster(Map<String, dynamic> item) async {
    final name = item['name']?.toString() ?? 'this consumable';
    final itemId = int.tryParse(item['id']?.toString() ?? '0') ?? 0;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text(
          'Remove Consumable Item',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: SizedBox(
          width: 440,
          child: RichText(
            softWrap: true,
            text: TextSpan(
              style: const TextStyle(
                color: AppTheme.textPrimaryColor,
                fontSize: 14,
                height: 1.5,
              ),
              children: [
                const TextSpan(text: 'Are you sure you want to remove '),
                TextSpan(
                  text: '"$name"',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const TextSpan(
                  text: ' from the consumables catalog? This cannot be undone.',
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: AppTheme.cancelButton,
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: AppTheme.dangerButton,
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    try {
      await HomeVisitService().deleteConsumableMaster(itemId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Consumable "$name" removed'),
            backgroundColor: Colors.green.shade600,
          ),
        );
        _loadHomeVisitConsumablesCatalog();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
      }
    }
  }

  Widget _buildHomeVisitConsumablesCatalog(bool isMobile) {
    if (_hvProceduresMaster.isEmpty &&
        !_isHVConsumableLoading &&
        _hvConsumableError == null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _loadHomeVisitConsumablesCatalog(),
      );
    }

    final query = _hvConsumableSearch.trim().toLowerCase();
    final filteredProcedures = query.isEmpty
        ? _hvProceduresMaster
        : _hvProceduresMaster.where((p) {
            final procMatch = p.name.toLowerCase().contains(query);
            final itemMatch = p.mappedConsumables.any(
              (c) => c.consumableName.toLowerCase().contains(query),
            );
            return procMatch || itemMatch;
          }).toList();

    final filteredConsumables = query.isEmpty
        ? _hvConsumablesMasterList
        : _hvConsumablesMasterList.where((item) {
            final nameMatch = (item['name']?.toString() ?? '')
                .toLowerCase()
                .contains(query);
            final unitMatch = (item['unit']?.toString() ?? '')
                .toLowerCase()
                .contains(query);
            return nameMatch || unitMatch;
          }).toList();

    int totalMappingsCount = 0;
    for (var p in _hvProceduresMaster) {
      totalMappingsCount += p.mappedConsumables.length;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header Bar
        Container(
          padding: EdgeInsets.fromLTRB(
            isMobile ? 16 : 24,
            isMobile ? 16 : 20,
            isMobile ? 16 : 24,
            16,
          ),
          child: isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHVConsumablesHeaderTitle(),
                    const SizedBox(height: 12),
                    _buildHVConsumablesSearchBar(),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: _buildHVConsumablesHeaderTitle(),
                    ),
                    const SizedBox(width: 16),
                    SizedBox(
                      width: 440,
                      child: _buildHVConsumablesSearchBar(),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 6),

        // Sub-Tab Switcher Row
        Padding(
          padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
          child: isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: [
                          _buildHVSubTabChip(
                            icon: Icons.medical_services_outlined,
                            color: AppTheme.primaryColor,
                            label: 'Procedures',
                            count: '${_hvProceduresMaster.length}',
                            isSelected: _hvCatalogSelectedTab == 0,
                            onTap: () =>
                                setState(() => _hvCatalogSelectedTab = 0),
                          ),
                          const SizedBox(width: 8),
                          _buildHVSubTabChip(
                            icon: Icons.inventory_2_outlined,
                            color: AppTheme.secondaryColor,
                            label: 'Consumables',
                            count: '${_hvConsumablesMasterList.length}',
                            isSelected: _hvCatalogSelectedTab == 1,
                            onTap: () =>
                                setState(() => _hvCatalogSelectedTab = 1),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_hvCatalogSelectedTab == 0)
                      SizedBox(
                        width: double.infinity,
                        height: 40,
                        child: ElevatedButton.icon(
                          onPressed: () => _showAddProcedureDialog(isMobile),
                          style: AppTheme.primaryButton.copyWith(
                            shape: WidgetStateProperty.all(
                              RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text(
                            'Add Procedure',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        height: 40,
                        child: ElevatedButton.icon(
                          onPressed: () =>
                              _showAddStandaloneConsumableDialog(isMobile),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.secondaryColor,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          icon: const Icon(
                            Icons.add_shopping_cart,
                            size: 16,
                            color: Colors.white,
                          ),
                          label: const Text(
                            'Add Consumable',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                )
              : Row(
                  children: [
                    _buildHVSubTabChip(
                      icon: Icons.medical_services_outlined,
                      color: AppTheme.primaryColor,
                      label: 'Procedures Catalog',
                      count: '${_hvProceduresMaster.length}',
                      isSelected: _hvCatalogSelectedTab == 0,
                      onTap: () => setState(() => _hvCatalogSelectedTab = 0),
                    ),
                    const SizedBox(width: 8),
                    _buildHVSubTabChip(
                      icon: Icons.inventory_2_outlined,
                      color: AppTheme.secondaryColor,
                      label: 'Master Consumable Items',
                      count: '${_hvConsumablesMasterList.length}',
                      isSelected: _hvCatalogSelectedTab == 1,
                      onTap: () => setState(() => _hvCatalogSelectedTab = 1),
                    ),
                    const Spacer(),
                    if (_hvCatalogSelectedTab == 0)
                      SizedBox(
                        height: 34,
                        child: ElevatedButton.icon(
                          onPressed: () => _showAddProcedureDialog(isMobile),
                          style: AppTheme.primaryButton.copyWith(
                            padding: WidgetStateProperty.all(
                              const EdgeInsets.symmetric(horizontal: 14),
                            ),
                            shape: WidgetStateProperty.all(
                              RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text(
                            'Add Procedure',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      )
                    else
                      SizedBox(
                        height: 34,
                        child: ElevatedButton.icon(
                          onPressed: () =>
                              _showAddStandaloneConsumableDialog(isMobile),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.secondaryColor,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          icon: const Icon(
                            Icons.add_shopping_cart,
                            size: 16,
                            color: Colors.white,
                          ),
                          label: const Text(
                            'Add Consumable',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 14),

        // Catalog Content View
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
            child: _isHVConsumableLoading
                ? const Center(child: CircularProgressIndicator())
                : _hvConsumableError != null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 48,
                          color: AppTheme.dangerColor.withOpacity(0.6),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _hvConsumableError!,
                          style: const TextStyle(
                            color: AppTheme.textSecondaryColor,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _loadHomeVisitConsumablesCatalog,
                          style: AppTheme.primaryButton,
                          icon: const Icon(Icons.refresh, size: 16),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : _hvCatalogSelectedTab == 0
                ? (filteredProcedures.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.medical_services_outlined,
                                size: 56,
                                color: Colors.grey.shade300,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                _hvConsumableSearch.isNotEmpty
                                    ? 'No procedures match "$_hvConsumableSearch"'
                                    : 'No Home Visit procedures registered yet',
                                style: TextStyle(
                                  fontSize: 15,
                                  color: Colors.grey.shade500,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Click "Add Procedure & Consumables" to create your first procedure master',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade400,
                                ),
                              ),
                            ],
                          ),
                        )
                      : _buildProceduresCatalogList(
                          filteredProcedures,
                          isMobile,
                        ))
                : _buildMasterConsumablesList(filteredConsumables, isMobile),
          ),
        ),
      ],
    );
  }

  Widget _buildMasterConsumablesList(
    List<Map<String, dynamic>> items,
    bool isMobile,
  ) {
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.inventory_2_outlined,
              size: 56,
              color: Colors.grey.shade300,
            ),
            const SizedBox(height: 16),
            Text(
              _hvConsumableSearch.isNotEmpty
                  ? 'No consumable items match "$_hvConsumableSearch"'
                  : 'No master consumable items registered yet',
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey.shade500,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Click "Add Consumable Item" to register new items',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade400),
            ),
          ],
        ),
      );
    }

    if (isMobile) {
      return ListView.separated(
        padding: const EdgeInsets.only(bottom: 24),
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemCount: items.length,
        itemBuilder: (ctx, i) {
          final item = items[i];
          final price =
              double.tryParse(item['unit_price']?.toString() ?? '0') ?? 0.0;
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppTheme.secondaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: AppTheme.secondaryColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['name']?.toString() ?? '',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Unit: ${item['unit']?.toString() ?? 'Pc'}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTheme.textSecondaryColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryColor.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '₹${price.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTheme.primaryColor,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 18,
                        color: AppTheme.primaryColor,
                      ),
                      tooltip: 'Edit Consumable',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      onPressed: () =>
                          _showEditStandaloneConsumableDialog(item, isMobile),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: AppTheme.dangerColor,
                      ),
                      tooltip: 'Remove',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      onPressed: () => _deleteConsumableMaster(item),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final tableMinWidth = constraints.maxWidth > 650
            ? constraints.maxWidth
            : 650.0;

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: tableMinWidth,
              maxWidth: tableMinWidth,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: AppTheme.borderColor),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        border: Border(
                          bottom: BorderSide(color: AppTheme.borderColor),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Expanded(
                            flex: 1,
                            child: Text(
                              '#',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textSecondaryColor,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 5,
                            child: Text(
                              'Consumable Item Name',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textSecondaryColor,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              'Unit',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textSecondaryColor,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              'Unit Price (₹)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textSecondaryColor,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 88,
                            child: Text(
                              'Actions',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textSecondaryColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.separated(
                        separatorBuilder: (_, __) => const Divider(
                          height: 1,
                          color: AppTheme.borderColor,
                        ),
                        itemCount: items.length,
                        itemBuilder: (ctx, i) {
                          final item = items[i];
                          final price =
                              double.tryParse(
                                item['unit_price']?.toString() ?? '0',
                              ) ??
                              0.0;
                          return Container(
                            color: i.isEven
                                ? Colors.white
                                : const Color(0xFFFAFBFC),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 14,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 1,
                                  child: Text(
                                    '${i + 1}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                      color: AppTheme.secondaryColor,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 5,
                                  child: Text(
                                    item['name']?.toString() ?? '',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                      color: AppTheme.textPrimaryColor,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    item['unit']?.toString() ?? 'Pc',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: AppTheme.textSecondaryColor,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    '₹${price.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: AppTheme.primaryColor,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 88,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      IconButton(
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 18,
                                          color: AppTheme.primaryColor,
                                        ),
                                        tooltip: 'Edit Consumable',
                                        padding: const EdgeInsets.all(4),
                                        constraints: const BoxConstraints(),
                                        onPressed: () =>
                                            _showEditStandaloneConsumableDialog(
                                              item,
                                              isMobile,
                                            ),
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          size: 18,
                                          color: AppTheme.dangerColor,
                                        ),
                                        tooltip: 'Remove',
                                        padding: const EdgeInsets.all(4),
                                        constraints: const BoxConstraints(),
                                        onPressed: () =>
                                            _deleteConsumableMaster(item),
                                      ),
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
            ),
          ),
        );
      },
    );
  }

  // Modal Dialog: Add Carried Kit Item / Equipment Master
  Future<void> _showAddCarriedKitItemDialog(bool isMobile) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String? selectedType;
    bool isSaving = false;

    final availableItemTypes = const [
      'Device',
      'Equipment',
      'Kit',
      'Monitoring Tool',
      'Accessories',
    ];

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setD) {
          return AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.inventory_outlined,
                    color: AppTheme.primaryColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Add Carried Kit Item / Equipment',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppTheme.textPrimaryColor,
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: isMobile ? double.infinity : 460,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: 'Kit Item Name ',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const TextSpan(
                              text: '*',
                              style: TextStyle(
                                color: AppTheme.logoRed,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: nameCtrl,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[a-zA-Z0-9\s.,/#\-\(\):;%+]'),
                          ),
                          LengthLimitingTextInputFormatter(80),
                        ],
                        decoration: AppTheme.standardInputDecoration(
                          label: null,
                          prefixIcon: Icons.medical_information_outlined,
                          hintText:
                              'e.g. BP Apparatus Digital, Portable Oxygen Cylinder',
                        ).copyWith(counterText: ''),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Kit item name is required';
                          }
                          final clean = v.trim();
                          if (clean.length < 2) {
                            return 'Min 2 characters required';
                          }
                          if (!RegExp(r'[a-zA-Z]').hasMatch(clean)) {
                            return 'Must contain alphabetical characters';
                          }
                          final isDuplicate = _hvKitItemsMasterList.any(
                            (item) =>
                                (item['name']
                                        ?.toString()
                                        .trim()
                                        .toLowerCase() ??
                                    '') ==
                                clean.toLowerCase(),
                          );
                          if (isDuplicate) {
                            return 'A kit item with this name already exists in the catalog';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      CustomDropdownSearch(
                        label: 'Item Type',
                        requiredMark: true,
                        hint: 'Select Item Type',
                        value: selectedType,
                        dropdownItems: availableItemTypes,
                        onChanged: (v) {
                          if (v != null) setD(() => selectedType = v);
                        },
                        validator: (v) =>
                            v == null ||
                                v.isEmpty ||
                                !availableItemTypes.contains(v)
                            ? 'Please select a valid item type'
                            : null,
                      ),
                      const SizedBox(height: 14),

                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: 'Description / Specifications',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: descCtrl,
                        maxLines: 3,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[a-zA-Z0-9\s.,/#\-\(\):;%+]'),
                          ),
                          LengthLimitingTextInputFormatter(100),
                        ],
                        decoration: AppTheme.standardInputDecoration(
                          label: null,
                          prefixIcon: Icons.notes_outlined,
                          hintText:
                              'e.g. Digital blood pressure monitor with cuff for adult home visits...',
                        ).copyWith(counterText: ''),
                        validator: (v) {
                          if (v != null && v.trim().isNotEmpty) {
                            final clean = v.trim();
                            if (!RegExp(r'[a-zA-Z]').hasMatch(clean)) {
                              return 'Description must contain alphabetical characters';
                            }
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                style: AppTheme.cancelButton,
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: isSaving
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setD(() => isSaving = true);
                        try {
                          if (selectedType == null || selectedType!.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Please select an item type'),
                              backgroundColor: AppTheme.dangerColor,
                            ),
                          );
                          return;
                        }
                        await HomeVisitService().createKitItemMaster({
                            'name': nameCtrl.text.trim(),
                            'item_type': selectedType!,
                            'description': descCtrl.text.trim().isEmpty
                                ? null
                                : descCtrl.text.trim(),
                          });

                          if (mounted) Navigator.pop(ctx, true);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Carried Kit Item "${nameCtrl.text.trim()}" saved successfully',
                                ),
                                backgroundColor: Colors.green.shade600,
                              ),
                            );
                          }
                        } catch (e) {
                          setD(() => isSaving = false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  e.toString().replaceFirst('Exception: ', ''),
                                ),
                                backgroundColor: AppTheme.dangerColor,
                              ),
                            );
                          }
                        }
                      },
                style: AppTheme.primaryButton,
                child: isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Save Kit Item'),
              ),
            ],
          );
        },
      ),
    );

    if (result == true) _loadHomeVisitKitItemsCatalog();
  }

  // Modal Dialog: Edit Carried Kit Item & Equipment
  Future<void> _showEditStandaloneKitItemDialog(
    Map<String, dynamic> item,
    bool isMobile,
  ) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(
      text: item['name']?.toString() ?? '',
    );
    final descCtrl = TextEditingController(
      text: item['description']?.toString() ?? '',
    );
    String selectedType = item['item_type']?.toString() ?? 'Device';
    bool isSaving = false;

    final availableItemTypes = [
      'Device',
      'Equipment',
      'Diagnostic',
      'Emergency Tool',
      'Accessory',
      'Other',
    ];
    if (!availableItemTypes.contains(selectedType)) {
      availableItemTypes.add(selectedType);
    }

    final itemId = int.tryParse(item['id']?.toString() ?? '0') ?? 0;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setD) {
          return AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.edit_outlined,
                    color: AppTheme.primaryColor,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Edit Carried Kit Item',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                ),
              ],
            ),
            content: SizedBox(
              width: isMobile ? double.infinity : 440,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: 'Kit Item Name ',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const TextSpan(
                              text: '*',
                              style: TextStyle(
                                color: AppTheme.logoRed,
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: nameCtrl,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[a-zA-Z0-9\s.,/#\-\(\):;%+]'),
                          ),
                          LengthLimitingTextInputFormatter(80),
                        ],
                        decoration: AppTheme.standardInputDecoration(
                          label: null,
                          prefixIcon: Icons.medical_information_outlined,
                          hintText:
                              'e.g. BP Apparatus Digital, Portable Oxygen Cylinder',
                        ).copyWith(counterText: ''),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Kit item name is required';
                          }
                          final clean = v.trim();
                          if (clean.length < 2) {
                            return 'Min 2 characters required';
                          }
                          if (!RegExp(r'[a-zA-Z]').hasMatch(clean)) {
                            return 'Must contain alphabetical characters';
                          }
                          final isDuplicate = _hvKitItemsMasterList.any(
                            (it) =>
                                (it['id']?.toString() !=
                                    item['id']?.toString()) &&
                                ((it['name']?.toString().trim().toLowerCase() ??
                                        '') ==
                                    clean.toLowerCase()),
                          );
                          if (isDuplicate) {
                            return 'A kit item with this name already exists in the catalog';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      CustomDropdownSearch(
                        label: 'Item Type',
                        requiredMark: true,
                        hint: 'Select Item Type',
                        value: selectedType,
                        dropdownItems: availableItemTypes,
                        onChanged: (v) {
                          if (v != null) setD(() => selectedType = v);
                        },
                        validator: (v) =>
                            v == null ||
                                v.isEmpty ||
                                !availableItemTypes.contains(v)
                            ? 'Please select a valid item type'
                            : null,
                      ),
                      const SizedBox(height: 14),

                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: 'Description / Specifications',
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: descCtrl,
                        maxLines: 3,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[a-zA-Z0-9\s.,/#\-\(\):;%+]'),
                          ),
                          LengthLimitingTextInputFormatter(100),
                        ],
                        decoration: AppTheme.standardInputDecoration(
                          label: null,
                          prefixIcon: Icons.notes_outlined,
                          hintText:
                              'e.g. Digital blood pressure monitor with cuff for adult home visits...',
                        ).copyWith(counterText: ''),
                        validator: (v) {
                          if (v != null && v.trim().isNotEmpty) {
                            final clean = v.trim();
                            if (!RegExp(r'[a-zA-Z]').hasMatch(clean)) {
                              return 'Description must contain alphabetical characters';
                            }
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                style: AppTheme.cancelButton,
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: isSaving
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setD(() => isSaving = true);
                        try {
                          await HomeVisitService().updateKitItemMaster(itemId, {
                            'name': nameCtrl.text.trim(),
                            'item_type': selectedType,
                            'description': descCtrl.text.trim().isEmpty
                                ? null
                                : descCtrl.text.trim(),
                          });

                          if (mounted) Navigator.pop(ctx, true);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Carried Kit Item "${nameCtrl.text.trim()}" updated successfully',
                                ),
                                backgroundColor: Colors.green.shade600,
                              ),
                            );
                          }
                        } catch (e) {
                          setD(() => isSaving = false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  e.toString().replaceFirst('Exception: ', ''),
                                ),
                                backgroundColor: AppTheme.dangerColor,
                              ),
                            );
                          }
                        }
                      },
                style: AppTheme.primaryButton,
                child: isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Save Changes'),
              ),
            ],
          );
        },
      ),
    );

    if (result == true) _loadHomeVisitKitItemsCatalog();
  }

  Widget _buildCarriedKitItemsCatalog(bool isMobile) {
    if (_hvKitItemsMasterList.isEmpty &&
        !_isHVKitItemsLoading &&
        _hvKitItemsError == null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _loadHomeVisitKitItemsCatalog(),
      );
    }

    final query = _hvKitItemsSearch.trim().toLowerCase();
    final filteredItems = _hvKitItemsMasterList.where((item) {
      final nameMatch = (item['name']?.toString() ?? '').toLowerCase().contains(
        query,
      );
      final typeMatch = (item['item_type']?.toString() ?? '')
          .toLowerCase()
          .contains(query);
      final descMatch = (item['description']?.toString() ?? '')
          .toLowerCase()
          .contains(query);
      final matchesSearch =
          query.isEmpty || nameMatch || typeMatch || descMatch;

      final type = item['item_type']?.toString() ?? '';
      final matchesCategory = () {
        if (_selectedHVCatalogCategoryFilter == 'Total Master Items')
          return true;
        if (_selectedHVCatalogCategoryFilter == 'Medical Devices') {
          return type == 'Device' || type == 'Medical Devices';
        }
        if (_selectedHVCatalogCategoryFilter == 'Equipment') {
          return type == 'Equipment';
        }
        if (_selectedHVCatalogCategoryFilter == 'Kits & Accessories') {
          return type != 'Device' &&
              type != 'Equipment' &&
              type != 'Medical Devices';
        }
        return true;
      }();

      return matchesSearch && matchesCategory;
    }).toList();

    int deviceCount = 0;
    int equipmentCount = 0;
    int kitCount = 0;
    for (var item in _hvKitItemsMasterList) {
      final type = item['item_type']?.toString() ?? '';
      if (type == 'Device' || type == 'Medical Devices') {
        deviceCount++;
      } else if (type == 'Equipment') {
        equipmentCount++;
      } else {
        kitCount++;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header Bar
        Container(
          padding: EdgeInsets.fromLTRB(
            isMobile ? 16 : 24,
            isMobile ? 16 : 20,
            isMobile ? 16 : 24,
            16,
          ),
          child: isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.inventory_outlined,
                            color: AppTheme.primaryColor,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Carried Kit Items & Equipment Catalog',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Manage standard devices, medical equipment, and kits carried by nurses during home visits',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildCarriedKitItemsSearchBar(),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 40,
                      child: ElevatedButton.icon(
                        onPressed: () => _showAddCarriedKitItemDialog(isMobile),
                        style: AppTheme.primaryButton.copyWith(
                          shape: WidgetStateProperty.all(
                            RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text(
                          'Add Carried Kit Item',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.inventory_outlined,
                                  color: AppTheme.primaryColor,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Text(
                                'Carried Kit Items & Equipment Catalog',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textPrimaryColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Manage standard devices, medical equipment, and kits carried by nurses during home visits',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    SizedBox(
                      width: 440,
                      child: _buildCarriedKitItemsSearchBar(),
                    ),
                  ],
                ),
        ),

        // Summary Stats Row with Add Button
        Padding(
          padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
          child: isMobile
              ? SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: [
                      _buildHVCatalogStatChip(
                        Icons.inventory_outlined,
                        AppTheme.primaryColor,
                        'Total Master Items',
                        '${_hvKitItemsMasterList.length}',
                      ),
                      const SizedBox(width: 8),
                      _buildHVCatalogStatChip(
                        Icons.medical_information_outlined,
                        AppTheme.secondaryColor,
                        'Medical Devices',
                        '$deviceCount',
                      ),
                      const SizedBox(width: 8),
                      _buildHVCatalogStatChip(
                        Icons.precision_manufacturing_outlined,
                        const Color(0xFF8B5CF6),
                        'Equipment',
                        '$equipmentCount',
                      ),
                      const SizedBox(width: 8),
                      _buildHVCatalogStatChip(
                        Icons.home_repair_service_outlined,
                        const Color(0xFFE53E3E),
                        'Kits & Accessories',
                        '$kitCount',
                      ),
                    ],
                  ),
                )
              : Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          children: [
                            _buildHVCatalogStatChip(
                              Icons.inventory_outlined,
                              AppTheme.primaryColor,
                              'Total Master Items',
                              '${_hvKitItemsMasterList.length}',
                            ),
                            const SizedBox(width: 8),
                            _buildHVCatalogStatChip(
                              Icons.medical_information_outlined,
                              AppTheme.secondaryColor,
                              'Medical Devices',
                              '$deviceCount',
                            ),
                            const SizedBox(width: 8),
                            _buildHVCatalogStatChip(
                              Icons.precision_manufacturing_outlined,
                              const Color(0xFF8B5CF6),
                              'Equipment',
                              '$equipmentCount',
                            ),
                            const SizedBox(width: 8),
                            _buildHVCatalogStatChip(
                              Icons.home_repair_service_outlined,
                              const Color(0xFFE53E3E),
                              'Kits & Accessories',
                              '$kitCount',
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    SizedBox(
                      height: 34,
                      child: ElevatedButton.icon(
                        onPressed: () => _showAddCarriedKitItemDialog(isMobile),
                        style: AppTheme.primaryButton.copyWith(
                          padding: WidgetStateProperty.all(
                            const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          shape: WidgetStateProperty.all(
                            RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text(
                          'Add Carried Kit Item',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 16),

        // Catalog List View
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
            child: _isHVKitItemsLoading
                ? const Center(child: CircularProgressIndicator())
                : _hvKitItemsError != null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 48,
                          color: AppTheme.dangerColor.withOpacity(0.6),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _hvKitItemsError!,
                          style: const TextStyle(
                            color: AppTheme.textSecondaryColor,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: _loadHomeVisitKitItemsCatalog,
                          style: AppTheme.primaryButton,
                          icon: const Icon(Icons.refresh, size: 16),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : filteredItems.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.inventory_outlined,
                          size: 56,
                          color: Colors.grey.shade300,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _hvKitItemsSearch.isNotEmpty
                              ? 'No kit items match "$_hvKitItemsSearch"'
                              : 'No master carried kit items registered yet',
                          style: TextStyle(
                            fontSize: 15,
                            color: Colors.grey.shade500,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Click "Add Carried Kit Item" to add devices or equipment to the catalog',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade400,
                          ),
                        ),
                      ],
                    ),
                  )
                : isMobile
                ? ListView.separated(
                    padding: const EdgeInsets.only(bottom: 24),
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemCount: filteredItems.length,
                    itemBuilder: (ctx, i) {
                      final item = filteredItems[i];
                      final itemId =
                          int.tryParse(item['id']?.toString() ?? '0') ?? 0;
                      final typeStr = item['item_type']?.toString() ?? 'Device';
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.borderColor),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppTheme.primaryColor.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item['name']?.toString() ?? '',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: AppTheme.textPrimaryColor,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppTheme.primaryColor
                                              .withOpacity(0.08),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Text(
                                          typeStr,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppTheme.primaryColor,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      if ((item['description']?.toString() ??
                                              '')
                                          .isNotEmpty)
                                        Text(
                                          item['description']?.toString() ?? '',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppTheme.textSecondaryColor,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                    color: AppTheme.primaryColor,
                                  ),
                                  tooltip: 'Edit Kit Item',
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 32,
                                    minHeight: 32,
                                  ),
                                  onPressed: () =>
                                      _showEditStandaloneKitItemDialog(
                                        item,
                                        isMobile,
                                      ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                    color: AppTheme.dangerColor,
                                  ),
                                  tooltip: 'Remove',
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 32,
                                    minHeight: 32,
                                  ),
                                  onPressed: () async {
                                    final confirm = await showDialog<bool>(
                                      context: context,
                                      builder: (c) => AlertDialog(
                                        backgroundColor: Colors.white,
                                        surfaceTintColor: Colors.transparent,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(14),
                                        ),
                                        title: const Text(
                                          'Remove Kit Item',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        content: SizedBox(
                                          width: 440,
                                          child: Text(
                                            'Are you sure you want to remove "${item['name']}"?',
                                            softWrap: true,
                                          ),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(c, false),
                                            child: const Text('Cancel'),
                                          ),
                                          ElevatedButton(
                                            onPressed: () => Navigator.pop(c, true),
                                            style: AppTheme.dangerButton,
                                            child: const Text('Remove'),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (confirm == true && itemId > 0) {
                                      try {
                                        await HomeVisitService()
                                            .deleteKitItemMaster(itemId);
                                        if (mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Kit item "${item['name']}" removed',
                                              ),
                                              backgroundColor:
                                                  Colors.green.shade600,
                                            ),
                                          );
                                          _loadHomeVisitKitItemsCatalog();
                                        }
                                      } catch (e) {
                                        if (mounted) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                e
                                                    .toString()
                                                    .replaceFirst('Exception: ', ''),
                                              ),
                                              backgroundColor:
                                                  AppTheme.dangerColor,
                                            ),
                                          );
                                        }
                                      }
                                    }
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  )
                : ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: AppTheme.borderColor),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 14,
                            ),
                            decoration: const BoxDecoration(
                              color: Color(0xFFF8FAFC),
                              border: Border(
                                bottom: BorderSide(color: AppTheme.borderColor),
                              ),
                            ),
                            child: const Row(
                              children: [
                                Expanded(
                                  flex: 1,
                                  child: Text(
                                    '#',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.textSecondaryColor,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 4,
                                  child: Text(
                                    'Kit Item Name',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.textSecondaryColor,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    'Type',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.textSecondaryColor,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 4,
                                  child: Text(
                                    'Description / Specs',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.textSecondaryColor,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 88,
                                  child: Text(
                                    'Actions',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.textSecondaryColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: ListView.separated(
                              separatorBuilder: (_, __) => const Divider(
                                height: 1,
                                color: AppTheme.borderColor,
                              ),
                              itemCount: filteredItems.length,
                              itemBuilder: (ctx, i) {
                                final item = filteredItems[i];
                                final itemId =
                                    int.tryParse(
                                      item['id']?.toString() ?? '0',
                                    ) ??
                                    0;
                                final typeStr =
                                    item['item_type']?.toString() ?? 'Device';
                                return Container(
                                  color: i.isEven
                                      ? Colors.white
                                      : const Color(0xFFFAFBFC),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 14,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 1,
                                        child: Text(
                                          '${i + 1}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                            color: AppTheme.primaryColor,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 4,
                                        child: Text(
                                          item['name']?.toString() ?? '',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13,
                                            color: AppTheme.textPrimaryColor,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          typeStr,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            color: AppTheme.primaryColor,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 4,
                                        child: Text(
                                          item['description']?.toString() ??
                                              '--',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppTheme.textSecondaryColor,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      SizedBox(
                                        width: 88,
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            IconButton(
                                              icon: const Icon(
                                                Icons.edit_outlined,
                                                size: 18,
                                                color: AppTheme.primaryColor,
                                              ),
                                              tooltip: 'Edit Kit Item',
                                              padding: const EdgeInsets.all(4),
                                              constraints:
                                                  const BoxConstraints(),
                                              onPressed: () =>
                                                  _showEditStandaloneKitItemDialog(
                                                    item,
                                                    isMobile,
                                                  ),
                                            ),
                                            const SizedBox(width: 8),
                                            IconButton(
                                              icon: const Icon(
                                                Icons.delete_outline,
                                                size: 18,
                                                color: AppTheme.dangerColor,
                                              ),
                                              tooltip: 'Remove',
                                              padding: EdgeInsets.zero,
                                              constraints:
                                                  const BoxConstraints(),
                                              onPressed: () async {
                                                final confirm =
                                                    await showDialog<bool>(
                                                      context: context,
                                                      builder: (c) =>
                                                          AlertDialog(
                                                            backgroundColor:
                                                                Colors.white,
                                                            surfaceTintColor:
                                                                Colors
                                                                    .transparent,
                                                            shape:
                                                                RoundedRectangleBorder(
                                                                  borderRadius:
                                                                      BorderRadius.circular(
                                                                        14,
                                                                      ),
                                                                ),
                                                            title: const Text(
                                                              'Remove Kit Item',
                                                              style: TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                              ),
                                                            ),
                                                            content: SizedBox(
                                                              width: 440,
                                                              child: Text(
                                                                'Are you sure you want to remove "${item['name']}"?',
                                                                softWrap: true,
                                                              ),
                                                            ),
                                                            actions: [
                                                              TextButton(
                                                                onPressed: () =>
                                                                    Navigator.pop(
                                                                      c,
                                                                      false,
                                                                    ),
                                                                child:
                                                                    const Text(
                                                                      'Cancel',
                                                                    ),
                                                              ),
                                                              ElevatedButton(
                                                                onPressed: () =>
                                                                    Navigator.pop(
                                                                      c,
                                                                      true,
                                                                    ),
                                                                style: AppTheme
                                                                    .dangerButton,
                                                                child:
                                                                    const Text(
                                                                      'Remove',
                                                                    ),
                                                              ),
                                                            ],
                                                          ),
                                                    );
                                                if (confirm == true &&
                                                    itemId > 0) {
                                                  try {
                                                    await HomeVisitService()
                                                        .deleteKitItemMaster(
                                                          itemId,
                                                        );
                                                    if (mounted) {
                                                      ScaffoldMessenger.of(
                                                        context,
                                                      ).showSnackBar(
                                                        SnackBar(
                                                          content: Text(
                                                            'Kit item "${item['name']}" removed',
                                                          ),
                                                          backgroundColor:
                                                              Colors
                                                                  .green
                                                                  .shade600,
                                                        ),
                                                      );
                                                      _loadHomeVisitKitItemsCatalog();
                                                    }
                                                  } catch (e) {
                                                    if (mounted) {
                                                      ScaffoldMessenger.of(
                                                        context,
                                                      ).showSnackBar(
                                                        SnackBar(
                                                          content: Text(
                                                            e
                                                                .toString()
                                                                .replaceFirst(
                                                                  'Exception: ',
                                                                  '',
                                                                ),
                                                          ),
                                                          backgroundColor:
                                                              AppTheme
                                                                  .dangerColor,
                                                        ),
                                                      );
                                                    }
                                                  }
                                                }
                                               },
                                             ),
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
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildCarriedKitItemsSearchBar() {
    return TextField(
      controller: _hvKitItemsSearchController,
      style: const TextStyle(fontSize: 13),
      decoration:
          AppTheme.standardInputDecoration(
            label: null,
            prefixIcon: Icons.search,
            hintText: 'Search kit items or equipment...',
          ).copyWith(
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: Color(0xFFE2E8F0),
                width: 1.0,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: Color(0xFFE2E8F0),
                width: 1.0,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: AppTheme.primaryColor,
                width: 1.4,
              ),
            ),
            suffixIcon: _hvKitItemsSearch.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, size: 16),
                    onPressed: () {
                      _hvKitItemsSearchController.clear();
                      setState(() => _hvKitItemsSearch = '');
                      _loadHomeVisitKitItemsCatalog();
                    },
                  )
                : null,
          ),
      onChanged: (v) => setState(() => _hvKitItemsSearch = v),
      onSubmitted: (_) => _loadHomeVisitKitItemsCatalog(),
    );
  }

  Widget _buildHVSubTabChip({
    required IconData icon,
    required Color color,
    required String label,
    required String count,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? color : color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? color : color.withValues(alpha: 0.25),
            width: isSelected ? 1.5 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.25),
                    blurRadius: 4,
                    offset: const Offset(0, 1.5),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: isSelected ? Colors.white : color, size: 15),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: isSelected ? Colors.white : color,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.25)
                    : color,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                count,
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHVCatalogStatChip(
    IconData icon,
    Color color,
    String label,
    String count,
  ) {
    final isSelected = _selectedHVCatalogCategoryFilter == label;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () {
        setState(() {
          _selectedHVCatalogCategoryFilter = label;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? color : color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? color : color.withValues(alpha: 0.25),
            width: isSelected ? 1.5 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.25),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: isSelected ? Colors.white : color, size: 16),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: isSelected ? Colors.white : color,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: isSelected
                    ? Colors.white.withValues(alpha: 0.25)
                    : color,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                count,
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHVConsumablesHeaderTitle() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.medical_services_outlined,
                color: AppTheme.primaryColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Home Visit Procedures & Consumables Catalog',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimaryColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Manage procedures, service charges, and consumable items mapped under each procedure',
          style: TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
        ),
      ],
    );
  }

  Widget _buildHVConsumablesSearchBar() {
    return TextField(
      controller: _hvSearchController,
      style: const TextStyle(fontSize: 13),
      decoration:
          AppTheme.standardInputDecoration(
            label: null,
            prefixIcon: Icons.search,
            hintText: 'Search procedure or consumable item...',
          ).copyWith(
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: Color(0xFFE2E8F0),
                width: 1.0,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: Color(0xFFE2E8F0),
                width: 1.0,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: AppTheme.primaryColor,
                width: 1.4,
              ),
            ),
            suffixIcon: _hvConsumableSearch.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, size: 16),
                    onPressed: () {
                      _hvSearchController.clear();
                      setState(() => _hvConsumableSearch = '');
                      _loadHomeVisitConsumablesCatalog();
                    },
                  )
                : null,
          ),
      onChanged: (v) {
        setState(() => _hvConsumableSearch = v);
      },
      onSubmitted: (_) => _loadHomeVisitConsumablesCatalog(),
    );
  }

  Widget _buildProceduresCatalogList(
    List<ProcedureMasterModel> procedures,
    bool isMobile,
  ) {
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 24),
      separatorBuilder: (_, __) => const SizedBox(height: 16),
      itemCount: procedures.length,
      itemBuilder: (ctx, i) {
        final proc = procedures[i];
        final isExpanded = _expandedProcedureIds.contains(proc.id);
        double totalConsumablesCost = 0.0;
        for (var item in proc.mappedConsumables) {
          totalConsumablesCost += (item.unitPrice * item.qtyPerProcedure);
        }

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Procedure Card Header
              InkWell(
                borderRadius: !isExpanded
                    ? BorderRadius.circular(14)
                    : const BorderRadius.vertical(top: Radius.circular(14)),
                onTap: () {
                  setState(() {
                    if (isExpanded) {
                      _expandedProcedureIds.remove(proc.id);
                    } else {
                      _expandedProcedureIds.add(proc.id);
                    }
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: !isExpanded
                        ? BorderRadius.circular(14)
                        : const BorderRadius.vertical(top: Radius.circular(14)),
                    border: !isExpanded
                        ? null
                        : const Border(
                            bottom: BorderSide(color: AppTheme.borderColor),
                          ),
                  ),
                  child: isMobile
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryColor.withOpacity(
                                      0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    Icons.healing_outlined,
                                    color: AppTheme.primaryColor,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    proc.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      color: AppTheme.textPrimaryColor,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(
                                    isExpanded
                                        ? Icons.keyboard_arrow_up
                                        : Icons.keyboard_arrow_down,
                                    size: 24,
                                    color: AppTheme.textSecondaryColor,
                                  ),
                                  tooltip: isExpanded
                                      ? 'Minimize / Collapse'
                                      : 'Expand Mapped Consumables',
                                  onPressed: () {
                                    setState(() {
                                      if (isExpanded) {
                                        _expandedProcedureIds.remove(proc.id);
                                      } else {
                                        _expandedProcedureIds.add(proc.id);
                                      }
                                    });
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Status: ${proc.status}  •  ${proc.mappedConsumables.length} mapped consumable items',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTheme.textSecondaryColor,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.secondaryColor.withOpacity(
                                      0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Charge: ₹${proc.procedureCharge.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                      color: AppTheme.secondaryColor,
                                    ),
                                  ),
                                ),
                                if (proc.mappedConsumables.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.primaryColor.withOpacity(
                                        0.1,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'Total Est: ₹${(proc.procedureCharge + totalConsumablesCost).toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                        color: AppTheme.primaryColor,
                                      ),
                                    ),
                                  ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                        color: AppTheme.primaryColor,
                                      ),
                                      tooltip: 'Edit Procedure',
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                        minWidth: 32,
                                        minHeight: 32,
                                      ),
                                      onPressed: () => _showEditProcedureDialog(
                                        proc,
                                        isMobile,
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.add_shopping_cart,
                                        size: 18,
                                        color: AppTheme.primaryColor,
                                      ),
                                      tooltip: 'Map Consumable Item',
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                        minWidth: 32,
                                        minHeight: 32,
                                      ),
                                      onPressed: () =>
                                          _showAddConsumableToProcedureDialog(
                                            proc,
                                            isMobile,
                                          ),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 18,
                                        color: AppTheme.dangerColor,
                                      ),
                                      tooltip: 'Remove Procedure',
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                        minWidth: 32,
                                        minHeight: 32,
                                      ),
                                      onPressed: () =>
                                          _deleteProcedureMaster(proc),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.healing_outlined,
                                color: AppTheme.primaryColor,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          proc.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                            color: AppTheme.textPrimaryColor,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${proc.mappedConsumables.length} mapped consumable items',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.textSecondaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Charge Badge
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.secondaryColor.withOpacity(
                                  0.12,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Charge: ₹${proc.procedureCharge.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: AppTheme.secondaryColor,
                                ),
                              ),
                            ),
                            if (proc.mappedConsumables.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Total Est: ₹${(proc.procedureCharge + totalConsumablesCost).toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: AppTheme.primaryColor,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(width: 8),
                            // Action Buttons
                            IconButton(
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 20,
                                color: AppTheme.primaryColor,
                              ),
                              tooltip: 'Edit Procedure',
                              onPressed: () =>
                                  _showEditProcedureDialog(proc, isMobile),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.add_shopping_cart,
                                size: 20,
                                color: AppTheme.primaryColor,
                              ),
                              tooltip: 'Map Consumable Item',
                              onPressed: () =>
                                  _showAddConsumableToProcedureDialog(
                                    proc,
                                    isMobile,
                                  ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 20,
                                color: AppTheme.dangerColor,
                              ),
                              tooltip: 'Remove Procedure',
                              onPressed: () => _deleteProcedureMaster(proc),
                            ),
                            // Minimize / Expand Toggle Icon
                            IconButton(
                              icon: Icon(
                                isExpanded
                                    ? Icons.keyboard_arrow_up
                                    : Icons.keyboard_arrow_down,
                                size: 24,
                                color: AppTheme.textSecondaryColor,
                              ),
                              tooltip: isExpanded
                                  ? 'Minimize / Collapse'
                                  : 'Expand Mapped Consumables',
                              onPressed: () {
                                setState(() {
                                  if (isExpanded) {
                                    _expandedProcedureIds.remove(proc.id);
                                  } else {
                                    _expandedProcedureIds.add(proc.id);
                                  }
                                });
                              },
                            ),
                          ],
                        ),
                ),
              ),

              // Procedure Mapped Consumables List (Shown only when isExpanded)
              if (isExpanded) ...[
                if (proc.mappedConsumables.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 16,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'No consumable items mapped under this procedure.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade500,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => _showAddConsumableToProcedureDialog(
                            proc,
                            isMobile,
                          ),
                          icon: const Icon(
                            Icons.add,
                            size: 14,
                            color: AppTheme.primaryColor,
                          ),
                          label: const Text(
                            'Add Consumable',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(bottom: 8),
                          child: Text(
                            'MAPPED CONSUMABLES (AUTO-DEDUCTED):',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textSecondaryColor,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final double tableWidth = constraints.maxWidth < 650
                                ? 650
                                : constraints.maxWidth;
                            return SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: SizedBox(
                                width: tableWidth,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    border: Border.all(
                                      color: AppTheme.borderColor,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 12,
                                        ),
                                        decoration: const BoxDecoration(
                                          color: Color(0xFFF8FAFC),
                                          borderRadius: BorderRadius.vertical(
                                            top: Radius.circular(9),
                                          ),
                                          border: Border(
                                            bottom: BorderSide(
                                              color: AppTheme.borderColor,
                                            ),
                                          ),
                                        ),
                                        child: const Row(
                                          children: [
                                            Expanded(
                                              flex: 4,
                                              child: Text(
                                                'Item Name',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppTheme
                                                      .textSecondaryColor,
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              flex: 2,
                                              child: Text(
                                                'Unit Price',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppTheme
                                                      .textSecondaryColor,
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              flex: 2,
                                              child: Text(
                                                'Qty / Procedure',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppTheme
                                                      .textSecondaryColor,
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              flex: 2,
                                              child: Text(
                                                'Total Item Cost',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppTheme
                                                      .textSecondaryColor,
                                                ),
                                              ),
                                            ),
                                            SizedBox(
                                              width: 36,
                                              child: Center(
                                                child: Text(
                                                  '',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                    color: AppTheme
                                                        .textSecondaryColor,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          for (
                                            int cIdx = 0;
                                            cIdx <
                                                proc.mappedConsumables.length;
                                            cIdx++
                                          ) ...[
                                            if (cIdx > 0)
                                              const Divider(
                                                height: 1,
                                                color: AppTheme.borderColor,
                                              ),
                                            Builder(
                                              builder: (ctx) {
                                                final item = proc
                                                    .mappedConsumables[cIdx];
                                                final itemTotalCost =
                                                    item.unitPrice *
                                                    item.qtyPerProcedure;

                                                return Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 16,
                                                        vertical: 12,
                                                      ),
                                                  color: cIdx.isEven
                                                      ? Colors.white
                                                      : const Color(0xFFFAFAFA),
                                                  child: Row(
                                                    children: [
                                                      Expanded(
                                                        flex: 4,
                                                        child: Text(
                                                          '${cIdx + 1}.  ${item.consumableName}',
                                                          style: const TextStyle(
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            fontSize: 13,
                                                            color: AppTheme
                                                                .textPrimaryColor,
                                                          ),
                                                        ),
                                                      ),
                                                      Expanded(
                                                        flex: 2,
                                                        child: Text(
                                                          '₹${item.unitPrice.toStringAsFixed(2)} / ${item.unit}',
                                                          style: const TextStyle(
                                                            fontSize: 12,
                                                            color: AppTheme
                                                                .textSecondaryColor,
                                                          ),
                                                        ),
                                                      ),
                                                      Expanded(
                                                        flex: 2,
                                                        child: Text(
                                                          '${item.qtyPerProcedure} ${item.unit}',
                                                          style: const TextStyle(
                                                            fontSize: 12,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            color: AppTheme
                                                                .textPrimaryColor,
                                                          ),
                                                        ),
                                                      ),
                                                      Expanded(
                                                        flex: 2,
                                                        child: Text(
                                                          '₹${itemTotalCost.toStringAsFixed(2)}',
                                                          style: const TextStyle(
                                                            fontSize: 12,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            color: AppTheme
                                                                .primaryColor,
                                                          ),
                                                        ),
                                                      ),
                                                      SizedBox(
                                                        width: 36,
                                                        child: IconButton(
                                                          icon: const Icon(
                                                            Icons.close,
                                                            size: 16,
                                                            color: AppTheme
                                                                .dangerColor,
                                                          ),
                                                          padding:
                                                              EdgeInsets.zero,
                                                          constraints:
                                                              const BoxConstraints(
                                                                minWidth: 32,
                                                                minHeight: 32,
                                                              ),
                                                          tooltip:
                                                              'Remove consumable mapping',
                                                          onPressed: () =>
                                                              _removeConsumableMapping(
                                                                proc,
                                                                item,
                                                              ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                );
                                              },
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.borderColor),
                          ),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Text(
                                'Estimated Consumables Total: ₹${totalConsumablesCost.toStringAsFixed(2)}  |  Total Procedure Billing: ₹${(proc.procedureCharge + totalConsumablesCost).toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textPrimaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class EditStaffDialog extends StatefulWidget {
  final UserModel user;
  final VoidCallback onSaved;

  const EditStaffDialog({
    Key? key,
    required this.user,
    required this.onSaved,
  }) : super(key: key);

  @override
  State<EditStaffDialog> createState() => _EditStaffDialogState();
}

class _EditStaffDialogState extends State<EditStaffDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _mobileController;
  final AdminController _adminController = AdminController();

  final _emailFocusNode = FocusNode();
  final _mobileFocusNode = FocusNode();

  String? _selectedRole;
  String? _selectedStatus;
  int? _selectedSpecializationId;
  List<Map<String, dynamic>> _specializations = [];
  List<String> _roles = [];

  bool _isSaving = false;
  bool _isLoadingRoles = false;
  bool _isLoadingSpecializations = false;
  String? _dialogError;

  String? _mobileDuplicateError;
  String? _emailDuplicateError;
  String _lastCheckedMobile = '';
  String _lastCheckedEmail = '';
  bool _isCheckingMobile = false;
  bool _isCheckingEmail = false;
  Map<String, dynamic>? _matchedMobileStaff;
  Map<String, dynamic>? _matchedEmailStaff;
  Timer? _emailDebounce;
  Timer? _mobileDebounce;

  late final String _initialName;
  late final String _initialEmail;
  late final String _initialMobile;
  late final String _initialRole;
  late final String _initialStatus;
  late final int? _initialSpecializationId;

  @override
  void initState() {
    super.initState();
    _initialName = (widget.user.rawFullname ?? '').trim();
    _initialEmail = widget.user.email.trim();
    _initialMobile = (widget.user.mobile ?? '').trim();
    _initialRole = widget.user.role;
    _initialStatus = widget.user.status;
    _initialSpecializationId = widget.user.specializationId;

    _nameController = TextEditingController(text: widget.user.rawFullname);
    _emailController = TextEditingController(text: widget.user.email);
    _mobileController = TextEditingController(text: widget.user.mobile ?? '');

    _selectedRole = widget.user.role;
    _selectedStatus = widget.user.status;
    _selectedSpecializationId = widget.user.specializationId;

    _lastCheckedEmail = _initialEmail;
    _lastCheckedMobile = _initialMobile;

    _loadSpecializations();
    _loadRoles();

    _mobileController.addListener(_onMobileChanged);
    _emailController.addListener(_onEmailChanged);
  }

  bool _hasChanges() {
    final currentName = _nameController.text.trim();
    final currentEmail = _emailController.text.trim();
    final currentMobile = _mobileController.text.trim();
    final currentRole = _selectedRole;
    final currentStatus = _selectedStatus;
    final currentSpecId =
        _selectedRole == 'Doctor' ? _selectedSpecializationId : null;
    final origSpecId =
        _initialRole == 'Doctor' ? _initialSpecializationId : null;

    return currentName != _initialName ||
        currentEmail != _initialEmail ||
        currentMobile != _initialMobile ||
        currentRole != _initialRole ||
        currentStatus != _initialStatus ||
        currentSpecId != origSpecId;
  }

  void _onMobileChanged() {
    _mobileDebounce?.cancel();
    final mobile = _mobileController.text.trim();
    if (mobile == _initialMobile) {
      if (_mobileDuplicateError != null || _matchedMobileStaff != null) {
        setState(() {
          _mobileDuplicateError = null;
          _matchedMobileStaff = null;
        });
        _formKey.currentState?.validate();
      }
      return;
    }

    if (mobile.length == 10 && RegExp(r'^[6-9]\d{9}$').hasMatch(mobile)) {
      _mobileDebounce = Timer(const Duration(milliseconds: 200), () {
        if (mobile != _lastCheckedMobile) {
          _lastCheckedMobile = mobile;
          _checkExistingMobile(mobile);
        }
      });
    } else {
      if (_mobileDuplicateError != null || _matchedMobileStaff != null) {
        setState(() {
          _mobileDuplicateError = null;
          _matchedMobileStaff = null;
        });
        _formKey.currentState?.validate();
      }
      if (mobile.length < 10) {
        _lastCheckedMobile = '';
      }
    }
  }

  void _onEmailChanged() {
    _emailDebounce?.cancel();
    final email = _emailController.text.trim();
    if (email.toLowerCase() == _initialEmail.toLowerCase()) {
      if (_emailDuplicateError != null || _matchedEmailStaff != null) {
        setState(() {
          _emailDuplicateError = null;
          _matchedEmailStaff = null;
        });
        _formKey.currentState?.validate();
      }
      return;
    }

    if (email.isNotEmpty &&
        !email.contains(RegExp(r'[A-Z]')) &&
        RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email)) {
      _emailDebounce = Timer(const Duration(milliseconds: 300), () {
        if (email != _lastCheckedEmail) {
          _lastCheckedEmail = email;
          _checkExistingEmail(email);
        }
      });
    } else {
      if (_emailDuplicateError != null || _matchedEmailStaff != null) {
        setState(() {
          _emailDuplicateError = null;
          _matchedEmailStaff = null;
        });
        _formKey.currentState?.validate();
      }
      if (email.isEmpty) {
        _lastCheckedEmail = '';
      }
    }
  }

  Future<void> _checkExistingMobile(String mobile) async {
    setState(() => _isCheckingMobile = true);
    try {
      final res = await _adminController.checkDuplicateStaff(
        mobile: mobile,
        excludeId: widget.user.id,
      );
      final mobileDup = res['mobileDuplicate'];
      if (mobileDup != null && mounted) {
        final name = mobileDup['fullname'] ?? 'Staff Member';
        final staffId = mobileDup['staff_unique_id'] ?? '';
        setState(() {
          _matchedMobileStaff = mobileDup;
          _mobileDuplicateError =
              'This mobile number is already registered to $name${staffId.isNotEmpty ? " ($staffId)" : ""}.';
        });
        _formKey.currentState?.validate();
        _showDuplicateStaffDialog(
          title: 'Mobile Number Already Registered',
          description:
              'A staff member is already registered with this mobile number ($mobile). Only one staff account is permitted per mobile number.',
          staff: mobileDup,
          fieldType: 'mobile',
        );
      } else if (mounted) {
        setState(() {
          _matchedMobileStaff = null;
          _mobileDuplicateError = null;
        });
        _formKey.currentState?.validate();
      }
    } catch (e) {
      print('Error checking mobile duplicate: $e');
    } finally {
      if (mounted) setState(() => _isCheckingMobile = false);
    }
  }

  Future<void> _checkExistingEmail(String email) async {
    setState(() => _isCheckingEmail = true);
    try {
      final res = await _adminController.checkDuplicateStaff(
        email: email,
        excludeId: widget.user.id,
      );
      final emailDup = res['emailDuplicate'];
      if (emailDup != null && mounted) {
        final name = emailDup['fullname'] ?? 'Staff Member';
        final staffId = emailDup['staff_unique_id'] ?? '';
        setState(() {
          _matchedEmailStaff = emailDup;
          _emailDuplicateError =
              'A staff member with this email already exists ($name${staffId.isNotEmpty ? ", $staffId" : ""}).';
        });
        _formKey.currentState?.validate();
        _showDuplicateStaffDialog(
          title: 'Email Address Already Registered',
          description:
              'A staff member is already registered with this email address ($email). Each staff account requires a unique email.',
          staff: emailDup,
          fieldType: 'email',
        );
      } else if (mounted) {
        setState(() {
          _matchedEmailStaff = null;
          _emailDuplicateError = null;
        });
        _formKey.currentState?.validate();
      }
    } catch (e) {
      print('Error checking email duplicate: $e');
    } finally {
      if (mounted) setState(() => _isCheckingEmail = false);
    }
  }

  Widget _buildDialogDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimaryColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showDuplicateStaffDialog({
    required String title,
    required String description,
    required Map<String, dynamic> staff,
    required String fieldType,
  }) {
    final name = staff['fullname'] ?? 'Staff Member';
    final staffId = staff['staff_unique_id'] ?? '';
    final role = staff['role'] ?? 'N/A';
    final value = fieldType == 'email'
        ? (staff['email'] ?? '')
        : (staff['mobile'] ?? '');

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          backgroundColor: Colors.white,
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.dangerColor.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: AppTheme.dangerColor,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
              ),
            ],
          ),
          content: Container(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF64748B),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (staffId.toString().isNotEmpty)
                        _buildDialogDetailRow('Staff ID', staffId.toString()),
                      _buildDialogDetailRow('Name', name.toString()),
                      _buildDialogDetailRow('Role', role.toString()),
                      if (value.toString().isNotEmpty)
                        _buildDialogDetailRow(
                          fieldType == 'email' ? 'Email' : 'Mobile',
                          value.toString(),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  fieldType == 'email'
                      ? 'Please enter a different email address to proceed.'
                      : 'Please enter a different mobile number to proceed.',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textSecondaryColor,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                if (fieldType == 'email') {
                  _emailDebounce?.cancel();
                  _lastCheckedEmail = '';
                  _emailController.clear();
                  setState(() {
                    _emailDuplicateError = null;
                    _matchedEmailStaff = null;
                  });
                  Future.microtask(() {
                    if (mounted) _emailFocusNode.requestFocus();
                  });
                } else {
                  _mobileDebounce?.cancel();
                  _lastCheckedMobile = '';
                  _mobileController.clear();
                  setState(() {
                    _mobileDuplicateError = null;
                    _matchedMobileStaff = null;
                  });
                  Future.microtask(() {
                    if (mounted) _mobileFocusNode.requestFocus();
                  });
                }
                _formKey.currentState?.validate();
              },
              style: AppTheme.primaryButton,
              child: Text(
                fieldType == 'email'
                    ? 'Enter Different Email'
                    : 'Enter Different Number',
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _loadRoles() async {
    setState(() => _isLoadingRoles = true);
    try {
      final rbacData = await _adminController.fetchRbacData();
      final rolesList = rbacData['roles'] as List<dynamic>? ?? [];
      final currentUserRole = Provider.of<AuthProvider>(
        context,
        listen: false,
      ).user?.role;

      final orderedRoles = [
        'Super Admin',
        'Admin',
        'Doctor',
        'Nurse',
        'Anaesthetist',
        'Front Desk',
        'Lab',
        'Pharmacy',
      ];
      final rNames = rolesList
          .map((r) => r['role_name']?.toString() ?? '')
          .where((r) {
            if (currentUserRole == 'Super Admin') return true;
            return r == 'Doctor' ||
                r == 'Nurse' ||
                r == 'Front Desk' ||
                r == 'Anaesthetist' ||
                r == 'Lab' ||
                r == 'Pharmacy' ||
                r == _selectedRole;
          })
          .toList();
      rNames.sort((a, b) {
        int indexA = orderedRoles.indexOf(a);
        int indexB = orderedRoles.indexOf(b);
        if (indexA == -1 && indexB == -1) return a.compareTo(b);
        if (indexA == -1) return 1;
        if (indexB == -1) return -1;
        return indexA.compareTo(indexB);
      });

      if (mounted) {
        setState(() {
          if (rNames.isNotEmpty) _roles = rNames;
          if (_selectedRole != null && !_roles.contains(_selectedRole)) {
            _roles.add(_selectedRole!);
          }
          _isLoadingRoles = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingRoles = false);
      }
    }
  }

  Future<void> _loadSpecializations() async {
    setState(() => _isLoadingSpecializations = true);
    try {
      final specs = await _adminController.fetchSpecializations();
      if (mounted) {
        setState(() {
          _specializations = specs;
          _isLoadingSpecializations = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingSpecializations = false);
      }
    }
  }

  @override
  void dispose() {
    _emailDebounce?.cancel();
    _mobileDebounce?.cancel();
    _emailFocusNode.dispose();
    _mobileFocusNode.dispose();
    _mobileController.removeListener(_onMobileChanged);
    _emailController.removeListener(_onEmailChanged);
    _nameController.dispose();
    _emailController.dispose();
    _mobileController.dispose();
    super.dispose();
  }

  Future<void> _saveChanges() async {
    if (_mobileDuplicateError != null || _emailDuplicateError != null) {
      setState(
        () => _dialogError = _mobileDuplicateError ?? _emailDuplicateError,
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      await _adminController.updateStaff(
        id: widget.user.id,
        fullname: _nameController.text.trim(),
        email: _emailController.text.trim(),
        mobile: _mobileController.text.trim(),
        role: _selectedRole ?? widget.user.role,
        status: _selectedStatus ?? widget.user.status,
        medicalLicense: null,
        specializationId: _selectedRole == 'Doctor'
            ? _selectedSpecializationId
            : null,
      );
      if (mounted) {
        Navigator.pop(context);
        widget.onSaved();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${_nameController.text.trim()} updated successfully!',
            ),
            backgroundColor: Colors.green.shade600,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final errText = e.toString().replaceFirst('Exception: ', '');
        setState(() {
          _dialogError = errText;
          if (errText.toLowerCase().contains('email')) {
            _emailDuplicateError = errText;
          }
          if (errText.toLowerCase().contains('mobile')) {
            _mobileDuplicateError = errText;
          }
        });
        _formKey.currentState?.validate();
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) async {
        if (didPop) return;
        DiscardDialogHelper.handleCancelOrDismiss(context, isDirty: _hasChanges());
      },
      child: AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
      ),
      title: const Text(
        'Edit Staff',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width > 500
            ? 450
            : MediaQuery.of(context).size.width * 0.9,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_dialogError != null)
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: Colors.redAccent,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _dialogError!,
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (widget.user.staffUniqueId != null) ...[
                  const Text(
                    'Staff ID',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: TextFormField(
                      initialValue: widget.user.staffUniqueId,
                      readOnly: true,
                      decoration: const InputDecoration(
                        hintText: 'Staff ID',
                        prefixIcon: Icon(Icons.pin_outlined),
                        fillColor: Color(0xFFE5E7EB),
                        filled: true,
                        helperText: 'Auto-generated ID',
                      ),
                    ),
                  ),
                ],
                const Text(
                  'Full Name',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _nameController,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) {
                    if (_dialogError != null) setState(() => _dialogError = null);
                  },
                  decoration: const InputDecoration(
                    hintText: 'Enter full name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'[a-zA-Z\s.]'),
                    ),
                    const CapitalizeWordsInputFormatter(),
                    LengthLimitingTextInputFormatter(60),
                  ],
                  validator: (val) => val == null || val.trim().isEmpty
                      ? 'Please enter a name'
                      : null,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Email Address',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _emailController,
                  focusNode: _emailFocusNode,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  onChanged: (_) {
                    if (_dialogError != null) setState(() => _dialogError = null);
                  },
                  decoration: InputDecoration(
                    hintText: 'Enter email address',
                    prefixIcon: const Icon(Icons.email_outlined),
                    suffixIcon: _isCheckingEmail
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppTheme.primaryColor,
                              ),
                            ),
                          )
                        : null,
                    errorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: AppTheme.dangerColor),
                    ),
                    focusedErrorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: AppTheme.dangerColor),
                    ),
                  ),
                  keyboardType: TextInputType.emailAddress,
                  inputFormatters: [
                    FilteringTextInputFormatter.deny(RegExp(r'\s')),
                    LengthLimitingTextInputFormatter(100),
                  ],
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Please enter Email Address';
                    }
                    if (val.trim().contains(RegExp(r'[A-Z]'))) {
                      return 'Please enter a valid email address';
                    }
                    if (!RegExp(
                      r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
                    ).hasMatch(val.trim())) {
                      return 'Please enter a valid email address';
                    }
                    if (_emailDuplicateError != null) {
                      return _emailDuplicateError;
                    }
                    return null;
                  },
                ),
                if (_emailDuplicateError != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.dangerColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppTheme.dangerColor.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: AppTheme.dangerColor,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _matchedEmailStaff != null
                                ? 'Registered to: ${_matchedEmailStaff!['fullname'] ?? "Staff"} (${_matchedEmailStaff!['staff_unique_id'] ?? "ID: N/A"}). Email already exists.'
                                : _emailDuplicateError!,
                            style: const TextStyle(
                              fontSize: 11.5,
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
                const Text(
                  'Mobile Number',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _mobileController,
                  focusNode: _mobileFocusNode,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  onChanged: (_) {
                    if (_dialogError != null) setState(() => _dialogError = null);
                  },
                  decoration: InputDecoration(
                    hintText: 'Enter mobile number',
                    prefixIcon: const Icon(Icons.phone_outlined),
                    counterText: "",
                    errorMaxLines: 2,
                    suffixIcon: _isCheckingMobile
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppTheme.primaryColor,
                              ),
                            ),
                          )
                        : null,
                    errorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: AppTheme.dangerColor),
                    ),
                    focusedErrorBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: AppTheme.dangerColor),
                    ),
                  ),
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Please enter a mobile number';
                    }
                    final clean = val.trim();
                    if (!RegExp(r'^[6-9]').hasMatch(clean)) {
                      return 'Mobile number must start with 6, 7, 8, or 9';
                    }
                    if (clean.length != 10) {
                      return 'Mobile number must be exactly 10 digits';
                    }
                    if (_mobileDuplicateError != null) {
                      return _mobileDuplicateError;
                    }
                    return null;
                  },
                ),
                if (_mobileDuplicateError != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.dangerColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppTheme.dangerColor.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: AppTheme.dangerColor,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _matchedMobileStaff != null
                                ? 'Registered to: ${_matchedMobileStaff!['fullname'] ?? "Staff"} (${_matchedMobileStaff!['staff_unique_id'] ?? "ID: N/A"}). Mobile number already exists.'
                                : _mobileDuplicateError!,
                            style: const TextStyle(
                              fontSize: 11.5,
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
                if (_isLoadingRoles)
                  const Center(child: CircularProgressIndicator())
                else
                  const Text(
                    'Role',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.black,
                    ),
                  ),
                const SizedBox(height: 10),
                CustomDropdownSearch(
                  label: '',
                  value: _selectedRole,
                  dropdownItems: _roles,
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedRole = val;
                        if (_selectedRole != 'Doctor') {
                          _selectedSpecializationId = null;
                        }
                      });
                    }
                  },
                ),
                if (_selectedRole == 'Doctor') ...[
                  const SizedBox(height: 16),
                  if (_isLoadingSpecializations)
                    const Center(child: CircularProgressIndicator())
                  else
                    CustomDropdownSearch(
                      label: 'Specialization',
                      value: _selectedSpecializationId?.toString(),
                      dropdownMap: {
                        for (var s in _specializations)
                          s['id'].toString(): s['name'].toString(),
                      },
                      onChanged: (val) {
                        setState(() {
                          _selectedSpecializationId =
                              val != null ? int.tryParse(val) : null;
                          _dialogError = null;
                        });
                      },
                      validator: (val) {
                        if (_selectedRole != 'Doctor') return null;
                        if (val == null || val.isEmpty) {
                          return 'Please select a specialization';
                        }
                        final validSpecIds = _specializations
                            .map((s) => s['id'].toString())
                            .toSet();
                        if (!validSpecIds.contains(val)) {
                          return 'Please select a valid specialization from the list';
                        }
                        return null;
                      },
                    ),
                ],
                const SizedBox(height: 16),
                const Text(
                  'Status',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 10),
                CustomDropdownSearch(
                  label: '',
                  value: _selectedStatus,
                  dropdownMap: const {
                    'active': 'Active',
                    'inactive': 'Inactive',
                    'suspended': 'Suspended',
                  },
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _selectedStatus = val;
                      });
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: _isSaving ? null : () => DiscardDialogHelper.handleCancelOrDismiss(context, isDirty: _hasChanges()),
          style: AppTheme.cancelButton,
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: (_isSaving || !_hasChanges()) ? null : _saveChanges,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.logoRed,
            foregroundColor: Colors.white,
            minimumSize: const Size(120, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 14,
            ),
          ),
          child: _isSaving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : const Text('Save'),
        ),
      ],
    ),
  );
  }
}

class AddUserDialog extends StatefulWidget {
  const AddUserDialog({Key? key}) : super(key: key);

  @override
  State<AddUserDialog> createState() => _AddUserDialogState();
}

class _AddUserDialogState extends State<AddUserDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _mobileController = TextEditingController();
  final _passwordController = TextEditingController();
  final _licenseController = TextEditingController();
  final AdminController _adminController = AdminController();

  String? _selectedRole;
  List<String> _roles = [
    'Admin',
    'Doctor',
    'Nurse',
    'Anaesthetist',
    'Front Desk',
    'Lab',
    'Pharmacy',
  ];
  int? _selectedSpecializationId;
  List<Map<String, dynamic>> _specializations = [];
  bool _isLoading = false;
  bool _isLoadingRoles = false;
  bool _isLoadingSpecializations = false;
  String? _errorMessage;
  bool _obscurePassword = true;

  String? _mobileDuplicateError;
  String? _emailDuplicateError;
  String _lastCheckedMobile = '';
  String _lastCheckedEmail = '';
  bool _isCheckingMobile = false;
  bool _isCheckingEmail = false;
  Map<String, dynamic>? _matchedMobileStaff;
  Map<String, dynamic>? _matchedEmailStaff;
  Timer? _emailDebounce;
  Timer? _mobileDebounce;
  final _emailFocusNode = FocusNode();
  final _mobileFocusNode = FocusNode();

  bool _isDirty() {
    return _nameController.text.trim().isNotEmpty ||
        _emailController.text.trim().isNotEmpty ||
        _mobileController.text.trim().isNotEmpty ||
        _licenseController.text.trim().isNotEmpty ||
        _selectedRole != null;
  }

  @override
  void initState() {
    super.initState();
    final currentUserRole = Provider.of<AuthProvider>(
      context,
      listen: false,
    ).user?.role;
    if (currentUserRole != 'Super Admin') {
      _roles.remove('Admin');
    }
    _passwordController.text = PasswordPolicy.generateSecurePassword();
    _loadSpecializations();
    _loadRoles();
    _mobileController.addListener(_onMobileChanged);
    _emailController.addListener(_onEmailChanged);
  }

  void _onMobileChanged() {
    _mobileDebounce?.cancel();
    final mobile = _mobileController.text.trim();
    if (mobile.length == 10 && RegExp(r'^[6-9]\d{9}$').hasMatch(mobile)) {
      _mobileDebounce = Timer(const Duration(milliseconds: 200), () {
        if (mobile != _lastCheckedMobile) {
          _lastCheckedMobile = mobile;
          _checkExistingMobile(mobile);
        }
      });
    } else {
      if (_mobileDuplicateError != null || _matchedMobileStaff != null) {
        setState(() {
          _mobileDuplicateError = null;
          _matchedMobileStaff = null;
        });
        _formKey.currentState?.validate();
      }
      if (mobile.length < 10) {
        _lastCheckedMobile = '';
      }
    }
  }

  void _onEmailChanged() {
    _emailDebounce?.cancel();
    final email = _emailController.text.trim();
    if (email.isNotEmpty &&
        !email.contains(RegExp(r'[A-Z]')) &&
        RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email)) {
      _emailDebounce = Timer(const Duration(milliseconds: 300), () {
        if (email != _lastCheckedEmail) {
          _lastCheckedEmail = email;
          _checkExistingEmail(email);
        }
      });
    } else {
      if (_emailDuplicateError != null || _matchedEmailStaff != null) {
        setState(() {
          _emailDuplicateError = null;
          _matchedEmailStaff = null;
        });
        _formKey.currentState?.validate();
      }
      if (email.isEmpty) {
        _lastCheckedEmail = '';
      }
    }
  }

  Future<void> _checkExistingMobile(String mobile) async {
    setState(() => _isCheckingMobile = true);
    try {
      final res = await _adminController.checkDuplicateStaff(mobile: mobile);
      final mobileDup = res['mobileDuplicate'];
      if (mobileDup != null && mounted) {
        final name = mobileDup['fullname'] ?? 'Staff Member';
        final staffId = mobileDup['staff_unique_id'] ?? '';
        setState(() {
          _matchedMobileStaff = mobileDup;
          _mobileDuplicateError =
              'This mobile number is already registered to $name${staffId.isNotEmpty ? " ($staffId)" : ""}.';
        });
        _formKey.currentState?.validate();
        _showDuplicateStaffDialog(
          title: 'Mobile Number Already Registered',
          description:
              'A staff member is already registered with this mobile number ($mobile). Only one staff account is permitted per mobile number.',
          staff: mobileDup,
          fieldType: 'mobile',
        );
      } else if (mounted) {
        setState(() {
          _matchedMobileStaff = null;
          _mobileDuplicateError = null;
        });
        _formKey.currentState?.validate();
      }
    } catch (e) {
      print('Error checking mobile duplicate: $e');
    } finally {
      if (mounted) setState(() => _isCheckingMobile = false);
    }
  }

  Future<void> _checkExistingEmail(String email) async {
    setState(() => _isCheckingEmail = true);
    try {
      final res = await _adminController.checkDuplicateStaff(email: email);
      final emailDup = res['emailDuplicate'];
      if (emailDup != null && mounted) {
        final name = emailDup['fullname'] ?? 'Staff Member';
        final staffId = emailDup['staff_unique_id'] ?? '';
        setState(() {
          _matchedEmailStaff = emailDup;
          _emailDuplicateError =
              'A staff member with this email already exists ($name${staffId.isNotEmpty ? ", $staffId" : ""}).';
        });
        _formKey.currentState?.validate();
        _showDuplicateStaffDialog(
          title: 'Email Address Already Registered',
          description:
              'A staff member is already registered with this email address ($email). Each staff account requires a unique email.',
          staff: emailDup,
          fieldType: 'email',
        );
      } else if (mounted) {
        setState(() {
          _matchedEmailStaff = null;
          _emailDuplicateError = null;
        });
        _formKey.currentState?.validate();
      }
    } catch (e) {
      print('Error checking email duplicate: $e');
    } finally {
      if (mounted) setState(() => _isCheckingEmail = false);
    }
  }

  Widget _buildDialogDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: AppTheme.textPrimaryColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showDuplicateStaffDialog({
    required String title,
    required String description,
    required Map<String, dynamic> staff,
    required String fieldType,
  }) {
    final name = staff['fullname'] ?? 'Staff Member';
    final staffId = staff['staff_unique_id'] ?? '';
    final role = staff['role'] ?? 'N/A';
    final value = fieldType == 'email'
        ? (staff['email'] ?? '')
        : (staff['mobile'] ?? '');

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          backgroundColor: Colors.white,
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.dangerColor.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: AppTheme.dangerColor,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
              ),
            ],
          ),
          content: Container(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF64748B),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (staffId.toString().isNotEmpty)
                        _buildDialogDetailRow('Staff ID', staffId.toString()),
                      _buildDialogDetailRow('Name', name.toString()),
                      _buildDialogDetailRow('Role', role.toString()),
                      if (value.toString().isNotEmpty)
                        _buildDialogDetailRow(
                          fieldType == 'email' ? 'Email' : 'Mobile',
                          value.toString(),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  fieldType == 'email'
                      ? 'Please enter a different email address to proceed.'
                      : 'Please enter a different mobile number to proceed.',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textSecondaryColor,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                if (fieldType == 'email') {
                  _emailDebounce?.cancel();
                  _lastCheckedEmail = '';
                  _emailController.clear();
                  setState(() {
                    _emailDuplicateError = null;
                    _matchedEmailStaff = null;
                  });
                  Future.microtask(() {
                    if (mounted) _emailFocusNode.requestFocus();
                  });
                } else {
                  _mobileDebounce?.cancel();
                  _lastCheckedMobile = '';
                  _mobileController.clear();
                  setState(() {
                    _mobileDuplicateError = null;
                    _matchedMobileStaff = null;
                  });
                  Future.microtask(() {
                    if (mounted) _mobileFocusNode.requestFocus();
                  });
                }
                _formKey.currentState?.validate();
              },
              style: AppTheme.primaryButton,
              child: Text(
                fieldType == 'email'
                    ? 'Enter Different Email'
                    : 'Enter Different Number',
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _loadRoles() async {
    setState(() => _isLoadingRoles = true);
    try {
      final rbacData = await _adminController.fetchRbacData();
      final rolesList = rbacData['roles'] as List<dynamic>? ?? [];
      final currentUserRole = Provider.of<AuthProvider>(
        context,
        listen: false,
      ).user?.role;

      final orderedRoles = [
        'Admin',
        'Doctor',
        'Nurse',
        'Anaesthetist',
        'Front Desk',
        'Lab',
        'Pharmacy',
      ];

      final names = rolesList
          .map((r) => (r['role_name'] ?? r['name'])?.toString().trim() ?? '')
          .where((name) {
            if (name.isEmpty || name == 'Super Admin') return false;
            if (currentUserRole == 'Super Admin') return true;
            return name != 'Admin';
          })
          .toList();

      names.sort((a, b) {
        int indexA = orderedRoles.indexOf(a);
        int indexB = orderedRoles.indexOf(b);
        if (indexA == -1 && indexB == -1) return a.compareTo(b);
        if (indexA == -1) return 1;
        if (indexB == -1) return -1;
        return indexA.compareTo(indexB);
      });

      if (mounted) {
        setState(() {
          if (names.isNotEmpty) _roles = names;
          _isLoadingRoles = false;
        });
      }
    } catch (e) {
      if (mounted) {
        final currentUserRole = Provider.of<AuthProvider>(
          context,
          listen: false,
        ).user?.role;
        setState(() {
          if (currentUserRole != 'Super Admin') {
            _roles.remove('Admin');
          }
          _isLoadingRoles = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading roles: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _loadSpecializations() async {
    setState(() => _isLoadingSpecializations = true);
    try {
      final specs = await _adminController.fetchSpecializations();
      setState(() {
        _specializations = specs;
        _isLoadingSpecializations = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingSpecializations = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading specializations: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _emailDebounce?.cancel();
    _mobileDebounce?.cancel();
    _emailFocusNode.dispose();
    _mobileFocusNode.dispose();
    _mobileController.removeListener(_onMobileChanged);
    _emailController.removeListener(_onEmailChanged);
    _nameController.dispose();
    _emailController.dispose();
    _mobileController.dispose();
    _passwordController.dispose();
    _licenseController.dispose();
    super.dispose();
  }

  Future<void> _createUser() async {
    if (_mobileDuplicateError != null || _emailDuplicateError != null) {
      setState(
        () => _errorMessage = _mobileDuplicateError ?? _emailDuplicateError,
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    if (_selectedRole == null || !_roles.contains(_selectedRole)) {
      setState(
        () => _errorMessage = 'Please select a valid role from the list',
      );
      return;
    }
    if (_selectedRole == 'Doctor') {
      final validSpecIds = _specializations
          .map((s) => s['id'].toString())
          .toSet();
      if (_selectedSpecializationId == null ||
          !validSpecIds.contains(_selectedSpecializationId.toString())) {
        setState(
          () => _errorMessage =
              'Please select a valid specialization from the list',
        );
        return;
      }
    }
    setState(() => _isLoading = true);

    try {
      await _adminController.createStaff(
        fullname: _nameController.text.trim(),
        email: _emailController.text.trim(),
        mobile: _mobileController.text.trim(),
        password: _passwordController.text.trim(),
        role: _selectedRole ?? '',
        medicalLicense: _licenseController.text.trim(),
        specializationId: _selectedRole == 'Doctor'
            ? _selectedSpecializationId
            : null,
      );

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('User created successfully'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        final errText = e.toString().replaceFirst('Exception: ', '');
        setState(() {
          _errorMessage = errText;
          if (errText.toLowerCase().contains('email')) {
            _emailDuplicateError = errText;
          }
          if (errText.toLowerCase().contains('mobile')) {
            _mobileDuplicateError = errText;
          }
        });
        _formKey.currentState?.validate();
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildFullNameField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Full Name',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.black,
          ),
        ),
        const SizedBox(height: 10),
        TextFormField(
          controller: _nameController,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) {
            if (_errorMessage != null) setState(() => _errorMessage = null);
          },
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z\s.]')),
            const CapitalizeWordsInputFormatter(),
            LengthLimitingTextInputFormatter(60),
          ],
          decoration: InputDecoration(
            hintText: 'Enter full name',
            hintStyle: const TextStyle(color: Color(0xFFCBD5E0), fontSize: 11),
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
              borderSide: const BorderSide(color: AppTheme.primaryColor),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppTheme.dangerColor),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppTheme.dangerColor),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
          ),
          validator: (val) =>
              val == null || val.isEmpty ? 'Please enter full name' : null,
        ),
      ],
    );
  }

  Widget _buildEmailField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Email Address',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.black,
          ),
        ),
        const SizedBox(height: 10),
        TextFormField(
          controller: _emailController,
          focusNode: _emailFocusNode,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          onChanged: (_) {
            if (_errorMessage != null) setState(() => _errorMessage = null);
          },
          keyboardType: TextInputType.emailAddress,
          maxLength: 100,
          inputFormatters: [
            FilteringTextInputFormatter.deny(RegExp(r'\s')),
            LengthLimitingTextInputFormatter(100),
          ],
          decoration: InputDecoration(
            hintText: 'Enter email address',
            hintStyle: const TextStyle(color: Color(0xFFCBD5E0), fontSize: 11),
            counterText: '',
            errorMaxLines: 2,
            suffixIcon: _isCheckingEmail
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  )
                : null,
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
              borderSide: const BorderSide(color: AppTheme.primaryColor),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppTheme.dangerColor),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppTheme.dangerColor),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
          ),
          validator: (val) {
            if (val == null || val.trim().isEmpty) {
              return 'Please enter Email Address';
            }
            if (val.trim().contains(RegExp(r'[A-Z]'))) {
              return 'Please enter a valid email address';
            }
            if (!RegExp(
              r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
            ).hasMatch(val.trim())) {
              return 'Please enter a valid email address';
            }
            if (_emailDuplicateError != null) {
              return _emailDuplicateError;
            }
            return null;
          },
        ),
        if (_emailDuplicateError != null) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: AppTheme.dangerColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppTheme.dangerColor.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline,
                  color: AppTheme.dangerColor,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _matchedEmailStaff != null
                        ? 'Registered to: ${_matchedEmailStaff!['fullname'] ?? "Staff"} (${_matchedEmailStaff!['staff_unique_id'] ?? "ID: N/A"}). Email already exists.'
                        : _emailDuplicateError!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.dangerColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMobileField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Mobile Number',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.black,
          ),
        ),
        const SizedBox(height: 10),
        TextFormField(
          controller: _mobileController,
          focusNode: _mobileFocusNode,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          onChanged: (_) {
            if (_errorMessage != null) setState(() => _errorMessage = null);
          },
          keyboardType: TextInputType.phone,
          maxLength: 10,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
          decoration: InputDecoration(
            hintText: 'Enter 10-digit number',
            hintStyle: const TextStyle(color: Color(0xFFCBD5E0), fontSize: 11),
            counterText: '',
            errorMaxLines: 2,
            suffixIcon: _isCheckingMobile
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  )
                : null,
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
              borderSide: const BorderSide(color: AppTheme.primaryColor),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppTheme.dangerColor),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppTheme.dangerColor),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
          ),
          validator: (val) {
            if (val == null || val.trim().isEmpty) {
              return 'Please enter mobile number';
            }
            final clean = val.trim();
            if (!RegExp(r'^[6-9]').hasMatch(clean)) {
              return 'Mobile number must start with 6, 7, 8, or 9';
            }
            if (clean.length != 10) {
              return 'Mobile number must be exactly 10 digits';
            }
            if (_mobileDuplicateError != null) {
              return _mobileDuplicateError;
            }
            return null;
          },
        ),
        if (_mobileDuplicateError != null) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: AppTheme.dangerColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppTheme.dangerColor.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline,
                  color: AppTheme.dangerColor,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _matchedMobileStaff != null
                        ? 'Registered to: ${_matchedMobileStaff!['fullname'] ?? "Staff"} (${_matchedMobileStaff!['staff_unique_id'] ?? "ID: N/A"}). Mobile number already exists.'
                        : _mobileDuplicateError!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.dangerColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPasswordField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Password',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.black,
          ),
        ),
        const SizedBox(height: 10),
        TextFormField(
          controller: _passwordController,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          onChanged: (_) {
            if (_errorMessage != null) setState(() => _errorMessage = null);
          },
          obscureText: _obscurePassword,
          maxLength: 16,
          inputFormatters: [LengthLimitingTextInputFormatter(16)],
          decoration: InputDecoration(
            counterText: '',
            hintText: 'Enter password',
            hintStyle: const TextStyle(color: Color(0xFFCBD5E0), fontSize: 11),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.refresh,
                    color: AppTheme.primaryColor,
                    size: 20,
                  ),
                  tooltip: 'Regenerate Password',
                  onPressed: () {
                    setState(() {
                      _passwordController.text =
                          PasswordPolicy.generateSecurePassword();
                      _obscurePassword = false;
                    });
                  },
                ),
                IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: AppTheme.textSecondaryColor,
                    size: 20,
                  ),
                  onPressed: () {
                    Future.microtask(() {
                      if (mounted) {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      }
                    });
                  },
                ),
              ],
            ),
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
              borderSide: const BorderSide(color: AppTheme.primaryColor),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppTheme.dangerColor),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppTheme.dangerColor),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
          ),
          validator: PasswordPolicy.validatePassword,
        ),
      ],
    );
  }

  Widget _buildSpecializationField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Specialization',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.black,
          ),
        ),
        const SizedBox(height: 10),
        _isLoadingSpecializations
            ? const Center(child: CircularProgressIndicator())
            : CustomDropdownSearch(
                label: '',
                hint: 'Select specialization',
                dropdownMap: {
                  for (var spec in _specializations)
                    spec['id'].toString(): spec['name'].toString(),
                },
                value: _selectedSpecializationId?.toString(),
                fillColor: AppTheme.backgroundColor,
                popupBgColor: Colors.white,
                borderColor: const Color(0xFFE2E8F0),
                focusedBorderColor: AppTheme.primaryColor,
                height: 52,
                hintFontSize: 11,
                onChanged: (val) {
                  setState(() {
                    _selectedSpecializationId = val != null
                        ? int.tryParse(val)
                        : null;
                  });
                },
                validator: (val) {
                  if (_selectedRole != 'Doctor') {
                    return null;
                  }
                  if (val == null || val.isEmpty) {
                    return 'Please select a specialization';
                  }
                  final validSpecIds = _specializations
                      .map((s) => s['id'].toString())
                      .toSet();
                  if (!validSpecIds.contains(val)) {
                    return 'Please select a valid specialization from the list';
                  }
                  return null;
                },
              ),
      ],
    );
  }

  Widget _buildLicenseField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Medical License',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.black,
          ),
        ),
        const SizedBox(height: 10),
        TextFormField(
          controller: _licenseController,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\-]')),
            LengthLimitingTextInputFormatter(30),
          ],
          decoration: InputDecoration(
            hintText: 'Optional',
            hintStyle: const TextStyle(color: Color(0xFFCBD5E0), fontSize: 11),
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
              borderSide: const BorderSide(color: AppTheme.primaryColor),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    final isMobile = screenWidth < 640;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) async {
        if (didPop) return;
        DiscardDialogHelper.handleCancelOrDismiss(context, isDirty: _isDirty());
      },
      child: Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        insetPadding: EdgeInsets.symmetric(
          horizontal: isMobile ? 16 : 40,
          vertical: isMobile ? 16 : 24,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 600,
            maxHeight: mediaQuery.size.height * (isMobile ? 0.9 : 0.85),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 20, 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Register New Staff',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => DiscardDialogHelper.handleCancelOrDismiss(context, isDirty: _isDirty()),
                    ),
                  ],
                ),
              ),
            const Divider(height: 1),
            // Scrollable form content
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_errorMessage != null)
                        Container(
                          padding: const EdgeInsets.all(10),
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline,
                                color: Colors.redAccent,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _errorMessage!,
                                  style: const TextStyle(
                                    color: Colors.red,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      // Row 1: Full Name | Email
                      if (isMobile) ...[
                        _buildFullNameField(),
                        const SizedBox(height: 16),
                        _buildEmailField(),
                      ] else
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _buildFullNameField()),
                            const SizedBox(width: 16),
                            Expanded(child: _buildEmailField()),
                          ],
                        ),
                      const SizedBox(height: 20),

                      // Row 2: Mobile | Password
                      if (isMobile) ...[
                        _buildMobileField(),
                        const SizedBox(height: 16),
                        _buildPasswordField(),
                      ] else
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _buildMobileField()),
                            const SizedBox(width: 16),
                            Expanded(child: _buildPasswordField()),
                          ],
                        ),
                      const SizedBox(height: 20),

                      // Row 3: Role (full width)
                      const Text(
                        'Role',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.black,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _isLoadingRoles
                          ? const Center(child: CircularProgressIndicator())
                          : CustomDropdownSearch(
                              label: '',
                              hint: 'Select Role',
                              dropdownItems: _roles,
                              value: _selectedRole,
                              fillColor: AppTheme.backgroundColor,
                              popupBgColor: Colors.white,
                              borderColor: const Color(0xFFE2E8F0),
                              focusedBorderColor: AppTheme.primaryColor,
                              height: 52,
                              hintFontSize: 11,
                              onChanged: (val) {
                                setState(() {
                                  _errorMessage = null;
                                  _selectedRole = val;
                                  if (_selectedRole != 'Doctor') {
                                    _selectedSpecializationId = null;
                                  }
                                });
                              },
                              validator: (val) =>
                                  val == null ||
                                      val.isEmpty ||
                                      !_roles.contains(val)
                                  ? 'Please select a valid role'
                                  : null,
                            ),

                      // Row 4: Specialization | Medical License (Doctor only)
                      if (_selectedRole == 'Doctor') ...[
                        const SizedBox(height: 20),
                        if (isMobile) ...[
                          _buildSpecializationField(),
                          const SizedBox(height: 16),
                          _buildLicenseField(),
                        ] else
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: _buildSpecializationField()),
                              const SizedBox(width: 16),
                              Expanded(child: _buildLicenseField()),
                            ],
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            // Actions
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: _isLoading ? null : () => DiscardDialogHelper.handleCancelOrDismiss(context, isDirty: _isDirty()),
                    style: AppTheme.cancelButton,
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _createUser,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.logoRed,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(120, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text('Create Staff'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
  }
}

class AdminPatientManagementWrapper extends StatefulWidget {
  final void Function([PatientModel? prefilledPatient]) onRegister;
  final Function(PatientModel) onCompleteProfile;
  final PatientModel? viewPatient;

  const AdminPatientManagementWrapper({
    Key? key,
    required this.onRegister,
    required this.onCompleteProfile,
    this.viewPatient,
  }) : super(key: key);

  @override
  State<AdminPatientManagementWrapper> createState() =>
      _AdminPatientManagementWrapperState();
}

class _AdminPatientManagementWrapperState
    extends State<AdminPatientManagementWrapper> {
  List<PatientModel> _dbPatients = [];
  bool _isLoading = false;
  String? _error;
  final PatientController _patientController = PatientController();

  @override
  void initState() {
    super.initState();
    _fetchPatients();
  }

  Future<void> _fetchPatients() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final patients = await _patientController.fetchPatients();
      if (mounted) setState(() => _dbPatients = patients);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PatientsView(
      patients: _dbPatients,
      isLoading: _isLoading,
      error: _error,
      initialSelectedPatient: widget.viewPatient,
      onCompleteProfile: widget.onCompleteProfile,
      onRefresh: _fetchPatients,
      onRegisterPatient: ([prefilledPatient]) =>
          widget.onRegister(prefilledPatient),
      onBookAppointment: (_) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Booking appointments from Admin Dashboard is currently not supported.',
            ),
          ),
        );
      },
    );
  }
}

class DashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double gap;
  final double dash;
  final double borderRadius;

  DashedBorderPainter({
    this.color = Colors.grey,
    this.strokeWidth = 1.0,
    this.gap = 3.0,
    this.dash = 5.0,
    this.borderRadius = 8.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width, size.height),
          Radius.circular(borderRadius),
        ),
      );

    final dashPath = Path();
    double distance = 0.0;
    for (final pathMetric in path.computeMetrics()) {
      while (distance < pathMetric.length) {
        dashPath.addPath(
          pathMetric.extractPath(distance, distance + dash),
          Offset.zero,
        );
        distance += dash + gap;
      }
    }
    canvas.drawPath(dashPath, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class LineChartPainter extends CustomPainter {
  final List<double> data;
  final double maxY;
  final int selectedIndex;
  final int todayIndex;

  LineChartPainter(
    this.data, {
    this.maxY = 20.0,
    this.selectedIndex = -1,
    this.todayIndex = -1,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final double topPadding = 24.0;
    final double bottomPadding = 12.0;
    final double plotHeight = math.max(10.0, size.height - topPadding - bottomPadding);
    final double effectiveMaxY = maxY <= 0 ? 1.0 : maxY;
    final double stepX = data.length <= 1 ? 0.0 : size.width / (data.length - 1);

    double getX(int index) => index * stepX;
    double getY(double value) =>
        topPadding + plotHeight - ((value / effectiveMaxY).clamp(0.0, 1.0) * plotHeight);

    // Horizontal grid lines
    final gridPaint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (int step = 0; step <= 4; step++) {
      final y = topPadding + (plotHeight * (step / 4.0));
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Vertical indicator line for selected day
    if (selectedIndex >= 0 && selectedIndex < data.length) {
      final selX = getX(selectedIndex);
      final selLinePaint = Paint()
        ..color = AppTheme.primaryColor.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawLine(
        Offset(selX, topPadding - 6),
        Offset(selX, topPadding + plotHeight + 6),
        selLinePaint,
      );
    }

    final paint = Paint()
      ..color = AppTheme.primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppTheme.primaryColor.withValues(alpha: 0.18),
          AppTheme.primaryColor.withValues(alpha: 0.01),
        ],
      ).createShader(Rect.fromLTWH(0, topPadding, size.width, plotHeight))
      ..style = PaintingStyle.fill;

    final path = Path();
    final fillPath = Path();

    path.moveTo(getX(0), getY(data[0]));
    fillPath.moveTo(getX(0), topPadding + plotHeight);
    fillPath.lineTo(getX(0), getY(data[0]));

    for (int i = 0; i < data.length - 1; i++) {
      final x1 = getX(i);
      final y1 = getY(data[i]);
      final x2 = getX(i + 1);
      final y2 = getY(data[i + 1]);

      final cx1 = x1 + (x2 - x1) / 2;
      final cy1 = y1;
      final cx2 = x1 + (x2 - x1) / 2;
      final cy2 = y2;

      path.cubicTo(cx1, cy1, cx2, cy2, x2, y2);
      fillPath.cubicTo(cx1, cy1, cx2, cy2, x2, y2);
    }

    fillPath.lineTo(size.width, topPadding + plotHeight);
    fillPath.close();

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(path, paint);

    // Points and Value Pills
    for (int i = 0; i < data.length; i++) {
      final pt = Offset(getX(i), getY(data[i]));
      final bool isSelected = i == selectedIndex;
      final bool isToday = i == todayIndex;

      // Outer halo
      if (isSelected) {
        final haloPaint = Paint()
          ..color = AppTheme.primaryColor.withValues(alpha: 0.22)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(pt, 11, haloPaint);
      } else if (isToday) {
        final haloPaint = Paint()
          ..color = AppTheme.secondaryColor.withValues(alpha: 0.25)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(pt, 9, haloPaint);
      }

      // Point circle
      final borderPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;
      final pointColor = isSelected
          ? AppTheme.primaryColor
          : (isToday ? AppTheme.secondaryColor : AppTheme.primaryColor);
      final pointPaint = Paint()
        ..color = pointColor
        ..style = PaintingStyle.fill;

      canvas.drawCircle(pt, 5.5, borderPaint);
      canvas.drawCircle(pt, 3.5, pointPaint);

      // Value pill above point
      final countText = data[i].toInt().toString();
      final textSpan = TextSpan(
        text: countText,
        style: TextStyle(
          color: isSelected
              ? Colors.white
              : (isToday ? AppTheme.secondaryColor : AppTheme.textPrimaryColor),
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
        ),
      );
      final textPainter = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
      )..layout();

      final pillWidth = math.max(18.0, textPainter.width + 10.0);
      final pillHeight = 16.0;
      final pillRect = Rect.fromCenter(
        center: Offset(pt.dx, pt.dy - 16.0),
        width: pillWidth,
        height: pillHeight,
      );

      final pillBgPaint = Paint()
        ..color = isSelected
            ? AppTheme.primaryColor
            : (isToday
                ? AppTheme.secondaryColor.withValues(alpha: 0.15)
                : const Color(0xFFF1F5F9))
        ..style = PaintingStyle.fill;

      final pillBorderPaint = Paint()
        ..color = isSelected
            ? AppTheme.primaryColor
            : (isToday ? AppTheme.secondaryColor : const Color(0xFFCBD5E1))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;

      final rrect = RRect.fromRectAndRadius(pillRect, const Radius.circular(8));
      canvas.drawRRect(rrect, pillBgPaint);
      canvas.drawRRect(rrect, pillBorderPaint);

      textPainter.paint(
        canvas,
        Offset(
          pillRect.center.dx - (textPainter.width / 2),
          pillRect.center.dy - (textPainter.height / 2),
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant LineChartPainter oldDelegate) =>
      oldDelegate.data != data ||
      oldDelegate.maxY != maxY ||
      oldDelegate.selectedIndex != selectedIndex ||
      oldDelegate.todayIndex != todayIndex;
}

class AdminHeaderDateTimeCard extends StatefulWidget {
  const AdminHeaderDateTimeCard({Key? key}) : super(key: key);

  @override
  State<AdminHeaderDateTimeCard> createState() =>
      _AdminHeaderDateTimeCardState();
}

class _AdminHeaderDateTimeCardState extends State<AdminHeaderDateTimeCard> {
  late Timer _timer;
  late DateTime _now;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _now = DateTime.now();
        });
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor.withOpacity(0.5)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.calendar_today_outlined,
            color: AppTheme.primaryColor,
            size: 20,
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                DateFormat('dd MMMM yyyy').format(_now),
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.textSecondaryColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                DateFormat('hh:mm a').format(_now),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textPrimaryColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
