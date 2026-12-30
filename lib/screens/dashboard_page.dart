import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import '../core/routes/route_constants.dart';
import '../core/routes/app_router.dart';
import '../utils/app_theme.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../controllers/auth_controller.dart';
import '../controllers/doctor/doctor_controller.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../widgets/nurse_widgets.dart' hide PatientModel;
import '../controllers/appointment_controller.dart';
import '../models/appointment_model.dart';
import 'new_consultation.dart';
import 'consultation_queue_view.dart';
import '../utils/date_formatter.dart';
import '../utils/logout_helper.dart';
import '../services/token_service.dart';
import '../widgets/user_profile_dialog.dart';
import '../widgets/access_denied_widget.dart';
import 'doctor_ipd_management.dart';
import 'ot_management.dart';
import 'ot_dictation_dashboard.dart';
import '../controllers/ot_controller.dart';
import '../controllers/lab_controller.dart';
import '../controllers/notification_controller.dart';
import '../widgets/notifications_dialog.dart';
import '../config/doctor_nav_config.dart';
import '../utils/sidebar_state.dart';
import '../utils/app_localizations.dart';
import '../widgets/app_top_bar_actions.dart';
import 'my_attendance_view.dart';
import '../widgets/consultation_documents_view.dart';
import '../widgets/document_view_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/unsaved_changes_helper.dart';
import '../utils/modal_history_helper.dart';
import 'patients_view.dart';
import 'appointments_view.dart';
import 'insurance_management_screen.dart';
import '../controllers/patient_controller.dart';
import '../models/patient_model.dart';
import 'dart:async';

class DashboardScreen extends StatefulWidget {
  final int initialIndex;
  final bool isEditingProfile;
  final AppointmentModel? activeAppointment;
  final int? initialOtTab;
  const DashboardScreen({
    Key? key,
    this.initialIndex = 0,
    this.isEditingProfile = false,
    this.activeAppointment,
    this.initialOtTab,
  }) : super(key: key);

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;
  final AppointmentController _appointmentController = AppointmentController();
  List<AppointmentModel> _doctorAppointments = [];
  List<Map<String, dynamic>> _consultations = [];
  bool _isLoading = true;
  bool _isLoadingConsultations = false;
  DateTime? _selectedDate = DateTime.now();
  String _appointmentsSearchQuery = '';
  final TextEditingController _appointmentsSearchCtrl = TextEditingController();
  int _appointmentsCurrentPage = 0;
  final int _appointmentsItemsPerPage = 10;
  final FocusNode _mainFocusNode = FocusNode();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final List<int> _tabHistory = [];
  bool _isRestoringHistory = false;
  bool _isNavigatingBack = false;
  AppointmentModel? _activeAppointment;
  bool _isEditingProfile = false;
  String? _selectedPatientName;
  String _selectedConsultationYearFilter = 'All';
  String _selectedConsultationPeriodFilter = 'All';
  DateTime? _consultationFilterDate;
  int _consultationsCurrentPage = 0;
  final int _consultationsItemsPerPage = 10;
  String _consultationSearchQuery = '';
  late TextEditingController _consultationSearchController;
  List<Map<String, dynamic>> _labReports = [];
  bool _isLoadingLabReports = false;
  String _labSearchQuery = '';
  String _labStatusFilter = 'All';
  bool _showOverduePanel = false;
  late TextEditingController _labSearchController;
  Set<int>? __expandedTestIds;
  Set<int> get _expandedTestIds => __expandedTestIds ??= {};
  final Set<String> _expandedLabGroupKeys = {};
  DoctorController get _doctorController => DoctorController();
  final OtController _otController = OtController();
  List<OtCase> _anaesthetistOtCases = [];
  OtCase? _otInitialSelectedCase;
  int? _otInitialTab;

  final PatientController _patientController = PatientController();
  List<PatientModel> _dbPatients = [];
  bool _isLoadingPatients = false;
  String? _patientError;

  Future<void> _fetchPatients() async {
    setState(() {
      _isLoadingPatients = true;
      _patientError = null;
    });
    try {
      final patients = await _patientController.fetchPatients();
      if (mounted) {
        setState(() {
          _dbPatients = patients;
          _isLoadingPatients = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingPatients = false;
          _patientError = e.toString();
        });
      }
    }
  }

  final GlobalKey<FormState> _profileFormKey = GlobalKey<FormState>();
  AutovalidateMode _profileAutovalidateMode = AutovalidateMode.disabled;
  String? _scheduleError;

  final FocusNode _qualFocusNode = FocusNode();
  final FocusNode _licenseFocusNode = FocusNode();
  final FocusNode _expFocusNode = FocusNode();
  final FocusNode _areasOfExpertiseFocusNode = FocusNode();
  final FocusNode _patientsFocusNode = FocusNode();
  final FocusNode _bioFocusNode = FocusNode();
  final FocusNode _clinicNameFocusNode = FocusNode();
  final FocusNode _clinicLocationFocusNode = FocusNode();
  final FocusNode _consultationFeeFocusNode = FocusNode();
  final FocusNode _slotDurationFocusNode = FocusNode();

  // Profile Controllers — Basic
  late TextEditingController _nameController;
  late TextEditingController _specController;
  late TextEditingController _emailController;
  late TextEditingController _mobileController;
  late TextEditingController _licenseController;
  late TextEditingController _qualController;
  late TextEditingController _expController;
  late TextEditingController _patientsController;
  late TextEditingController _bioController;
  // Professional Core
  late TextEditingController _areasOfExpertiseController;
  // Availability
  List<String>? _availableDays;
  late TextEditingController _slotStartController;
  late TextEditingController _slotEndController;
  late TextEditingController _slotDurationController;
  late TextEditingController _leaveBlockDatesController;
  List<String>? _weeklyOffDays;
  List<String>? _specificLeaveDates;
  // Clinic / Hospital
  late TextEditingController _clinicNameController;
  late TextEditingController _clinicLocationController;
  late TextEditingController _consultationFeeController;

  List<Map<String, dynamic>> _notifications = [];
  Timer? _notificationsTimer;

  Future<void> _fetchNotifications() async {
    try {
      final list = await NotificationController().fetchNotifications();
      if (mounted) {
        setState(() {
          _notifications = list;
        });
      }
    } catch (e) {
      debugPrint('Error fetching notifications: $e');
    }
  }

  bool _isFutureAppointmentDate(String? dateStr) {
    if (dateStr == null || dateStr.trim().isEmpty) return false;
    final dt = DateFormatter.toDateTime(dateStr);
    if (dt != null) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final apptDateOnly = DateTime(dt.year, dt.month, dt.day);
      return apptDateOnly.isAfter(today);
    }
    final clean = dateStr.replaceAll('/', '-').trim();
    final parts = clean.split('-');
    if (parts.length == 3) {
      int? y, m, d;
      if (parts[0].length == 4) {
        y = int.tryParse(parts[0]);
        m = int.tryParse(parts[1]);
        d = int.tryParse(parts[2].split(' ')[0]);
      } else if (parts[2].split(' ')[0].length == 4) {
        d = int.tryParse(parts[0]);
        m = int.tryParse(parts[1]);
        y = int.tryParse(parts[2].split(' ')[0]);
      }
      if (y != null && m != null && d != null) {
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final apptDateOnly = DateTime(y, m, d);
        return apptDateOnly.isAfter(today);
      }
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    _isEditingProfile = widget.isEditingProfile;
    if (widget.activeAppointment != null &&
        _isFutureAppointmentDate(widget.activeAppointment!.appointmentDate)) {
      _activeAppointment = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Cannot start consultation before the appointment date',
              ),
              backgroundColor: AppTheme.dangerColor,
            ),
          );
          context.go(AppRoutes.doctorDashboard);
        }
      });
    } else {
      _activeAppointment = widget.activeAppointment;
    }
    if (widget.initialOtTab != null) {
      _otInitialTab = widget.initialOtTab;
    }

    final user = Provider.of<AuthProvider>(context, listen: false).user;
    final hasTimings =
        user?.role != 'Doctor' ||
        (user?.doctorProfile?.slotStartTime != null &&
            user!.doctorProfile!.slotStartTime!.isNotEmpty &&
            user.doctorProfile?.slotEndTime != null &&
            user.doctorProfile!.slotEndTime!.isNotEmpty &&
            user.doctorProfile?.slotDuration != null &&
            user.doctorProfile!.slotDuration!.isNotEmpty &&
            user.doctorProfile?.availableDays != null &&
            user.doctorProfile!.availableDays!.isNotEmpty);
    if (!hasTimings && widget.initialIndex == 0) {
      _selectedIndex = 2;
      _isEditingProfile = true;
    }

    _initControllers();
    _fetchDoctorData();
    _fetchLabReports();
    if (user?.hasPermission('view_patients') ?? false) {
      _fetchPatients();
    }
    _fetchNotifications();
    _notificationsTimer = Timer.periodic(const Duration(seconds: 6), (timer) {
      _fetchNotifications();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final user = Provider.of<AuthProvider>(context).user;
    if (user != null && _doctorAppointments.isEmpty && !_isLoading) {
      _fetchDoctorData();
    }
  }

  @override
  void didUpdateWidget(covariant DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialIndex != oldWidget.initialIndex ||
        widget.isEditingProfile != oldWidget.isEditingProfile ||
        widget.activeAppointment != oldWidget.activeAppointment ||
        widget.initialOtTab != oldWidget.initialOtTab) {
      setState(() {
        if (!_isRestoringHistory &&
            widget.initialIndex != oldWidget.initialIndex) {
          if (_tabHistory.isEmpty ||
              _tabHistory.last != oldWidget.initialIndex) {
            _tabHistory.add(oldWidget.initialIndex);
            if (_tabHistory.length > 15) _tabHistory.removeAt(0);
          }
        }
        _isRestoringHistory = false;
        _selectedIndex = widget.initialIndex;
        _isEditingProfile = widget.isEditingProfile;
        if (widget.activeAppointment != null &&
            _isFutureAppointmentDate(
              widget.activeAppointment!.appointmentDate,
            )) {
          _activeAppointment = null;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Cannot start consultation before the appointment date',
                  ),
                  backgroundColor: AppTheme.dangerColor,
                ),
              );
              context.go(AppRoutes.doctorDashboard);
            }
          });
        } else {
          _activeAppointment = widget.activeAppointment;
        }
        _otInitialTab = widget.initialOtTab;
      });

      final bool returnedToDashboard =
          widget.initialIndex == 0 &&
          (oldWidget.initialIndex != 0 ||
              (oldWidget.activeAppointment != null &&
                  widget.activeAppointment == null));
      if (returnedToDashboard) {
        _fetchDoctorData();
      }
    }
  }

  void _initControllers() {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    _nameController = TextEditingController(text: user?.rawFullname ?? '');
    _specController = TextEditingController(text: user?.specialization ?? '');
    _emailController = TextEditingController(text: user?.email ?? '');
    _mobileController = TextEditingController(text: user?.mobile ?? '');
    _licenseController = TextEditingController(
      text: user?.medicalLicense ?? '',
    );
    _qualController = TextEditingController(text: user?.qualification ?? '');
    _expController = TextEditingController(text: user?.experience ?? '');
    _patientsController = TextEditingController(
      text: user?.numberPatientsAttended?.toString() ?? '0',
    );
    _bioController = TextEditingController(text: user?.bio ?? '');

    _areasOfExpertiseController = TextEditingController(
      text: user?.areasOfExpertise ?? '',
    );

    _availableDays = user?.availableDays != null
        ? List.from(user!.availableDays!)
        : [];

    _slotStartController = TextEditingController(
      text: user?.slotStartTime ?? '',
    );
    _slotEndController = TextEditingController(text: user?.slotEndTime ?? '');
    _slotDurationController = TextEditingController(
      text: user?.slotDuration ?? '',
    );
    _leaveBlockDatesController = TextEditingController();

    _weeklyOffDays = [
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ].where((day) => !_availableDays!.contains(day)).toList();

    _specificLeaveDates = [];
    if (user?.specificLeaveDates != null)
      _specificLeaveDates!.addAll(user!.specificLeaveDates!);

    _clinicNameController = TextEditingController(text: user?.clinicName ?? '');
    _clinicLocationController = TextEditingController(
      text: user?.clinicLocation ?? '',
    );
    _consultationFeeController = TextEditingController(
      text: user?.consultationFee ?? '',
    );
    _consultationSearchController = TextEditingController();
    _consultationSearchController.addListener(() {
      if (_consultationSearchQuery != _consultationSearchController.text) {
        setState(() {
          _consultationSearchQuery = _consultationSearchController.text;
          _consultationsCurrentPage = 0;
        });
      }
    });
    _labSearchController = TextEditingController();
    _appointmentsSearchCtrl.addListener(() {
      setState(() {
        _appointmentsSearchQuery = _appointmentsSearchCtrl.text;
      });
    });
    _selectedDate = DateTime.now();
  }

  int? _parseDuration(String text) {
    final RegExp regExp = RegExp(r'\d+');
    final match = regExp.firstMatch(text);
    if (match != null) {
      return int.tryParse(match.group(0)!);
    }
    return null;
  }

  @override
  void dispose() {
    try {
      ScaffoldMessenger.of(context).clearSnackBars();
    } catch (_) {}
    _notificationsTimer?.cancel();
    _mainFocusNode.dispose();
    _qualFocusNode.dispose();
    _licenseFocusNode.dispose();
    _expFocusNode.dispose();
    _areasOfExpertiseFocusNode.dispose();
    _patientsFocusNode.dispose();
    _bioFocusNode.dispose();
    _clinicNameFocusNode.dispose();
    _clinicLocationFocusNode.dispose();
    _consultationFeeFocusNode.dispose();
    _slotDurationFocusNode.dispose();
    _nameController.dispose();
    _specController.dispose();
    _emailController.dispose();
    _mobileController.dispose();
    _licenseController.dispose();
    _qualController.dispose();
    _expController.dispose();
    _patientsController.dispose();
    _bioController.dispose();
    _areasOfExpertiseController.dispose();
    _slotStartController.dispose();
    _slotEndController.dispose();
    _slotDurationController.dispose();
    _leaveBlockDatesController.dispose();
    _clinicNameController.dispose();
    _clinicLocationController.dispose();
    _consultationFeeController.dispose();
    _consultationSearchController.dispose();
    _labSearchController.dispose();
    _appointmentsSearchCtrl.dispose();
    super.dispose();
  }

  void _showNotificationsOverlay() {
    NotificationsDialog.show(
      context,
      subtitle: 'Clinical alerts, lab updates & patient notices',
      initialNotifications: _notifications,
      onNotificationsUpdated: (list) {
        if (mounted) {
          setState(() => _notifications = list);
        }
      },
      onNotificationTap: _handleDoctorNotificationTap,
    );
  }

  void _handleDoctorNotificationTap(Map<String, dynamic> n) {
    final type = (n['type'] ?? '').toString();
    final title = (n['title'] ?? '').toString().toLowerCase();
    final message = (n['message'] ?? '').toString().toLowerCase();

    Map<String, dynamic> metadata = {};
    if (n['metadata'] != null) {
      if (n['metadata'] is Map) {
        metadata = Map<String, dynamic>.from(n['metadata']);
      } else if (n['metadata'] is String) {
        try {
          metadata = jsonDecode(n['metadata']);
        } catch (_) {}
      }
    }

    // ICU / Vitals Alert -> IPD Monitoring or IPD tab
    if (type == 'ICUAlert' ||
        title.contains('icu') ||
        title.contains('critical alert') ||
        title.contains('vital') ||
        message.contains('vitals') ||
        message.contains('icu')) {
      final admId = metadata['id'] ?? metadata['admission_id'];
      if (admId != null) {
        final extraPayload = Map<String, dynamic>.from(metadata)
          ..['id'] = admId;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            context.go(AppRoutes.doctorIpdMonitoring, extra: extraPayload);
          }
        });
      } else {
        setState(() {
          _selectedIndex = 3; // IPD Management
        });
      }
      return;
    }

    // Lab Alerts -> Lab Reports tab with search filter
    if (type == 'LabCompleted' ||
        type.toLowerCase().contains('lab') ||
        title.contains('lab') ||
        message.contains('lab')) {
      final patientName =
          metadata['patient_name']?.toString() ??
          metadata['patient_display_id']?.toString();
      setState(() {
        if (patientName != null && patientName.isNotEmpty) {
          _labSearchQuery = patientName;
        }
        _selectedIndex = 6; // Laboratory
      });
      return;
    }

    // OT / Surgery Alerts -> OT Management
    if (type.toLowerCase().contains('ot') ||
        title.contains('ot') ||
        title.contains('surgery') ||
        message.contains('surgery') ||
        message.contains('operation')) {
      setState(() {
        _selectedIndex = 4; // OT Management
      });
      return;
    }

    // Home Visit Alerts -> Home Visit Care
    if (type.toLowerCase().contains('home') ||
        title.contains('home visit') ||
        title.contains('home care') ||
        message.contains('home visit')) {
      setState(() {
        _selectedIndex = 7;
      });
      return;
    }

    // Consultation / Appointment Alerts -> Dashboard / Appointments
    if (type.toLowerCase().contains('appointment') ||
        title.contains('appointment') ||
        message.contains('appointment') ||
        title.contains('consultation')) {
      setState(() {
        _selectedIndex = 0;
      });
      return;
    }

    // Default fallback
    setState(() {
      _selectedIndex = 0;
    });
  }

  void _showSearchOverlay() {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Search',
      barrierColor: Colors.black.withOpacity(0.4),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, anim1, anim2) {
        return SearchOverlay(
          patients: _doctorAppointments
              .map((e) => {'name': e.patientName, 'phone': '', 'age': '24'})
              .toList(),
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

  bool _isDoctorMatch(AppointmentModel appt, UserModel? user) {
    if (user == null) return false;
    if (user.role == 'Admin' || user.role == 'Super Admin') return true;

    // 1. Direct ID match (check numeric and string, both id and user.id)
    if (appt.doctorId != null && user.id != 0) {
      if (appt.doctorId == user.id ||
          appt.doctorId.toString() == user.id.toString()) {
        return true;
      }
    }

    // 2. Doctor display ID / staffUniqueId match (case-insensitive, trimmed)
    final apptDocDisp = appt.doctorDisplayId?.trim().toLowerCase();
    final userStaffId = user.staffUniqueId?.trim().toLowerCase();
    if (apptDocDisp != null &&
        apptDocDisp.isNotEmpty &&
        userStaffId != null &&
        userStaffId.isNotEmpty) {
      if (apptDocDisp == userStaffId) return true;
    }

    // 3. Name matching via helper
    if (_isDoctorNameMatch(appt.doctorName, user)) {
      return true;
    }

    // 4. Substring fallback on doctor name
    final docNameLower = appt.doctorName.trim().toLowerCase();
    final userRawName = (user.rawFullname ?? user.fullname)
        .trim()
        .toLowerCase();
    if (docNameLower.isNotEmpty && userRawName.isNotEmpty) {
      if (docNameLower.contains(userRawName) ||
          userRawName.contains(docNameLower)) {
        return true;
      }
    }

    return false;
  }

  bool _isDoctorNameMatch(dynamic docName, UserModel? user) {
    if (user == null) return false;
    if (user.role == 'Admin' || user.role == 'Super Admin') return true;
    if (docName == null) return false;
    final String sDoc = docName.toString().trim();
    if (sDoc.isEmpty) return false;

    String clean(String s) {
      return s
          .toLowerCase()
          .replaceAll(
            RegExp(r'\b(dr|doctor|prof|mr|mrs|ms)\b\.?', caseSensitive: false),
            ' ',
          )
          .replaceAll(RegExp(r'[^a-zA-Z0-9\s]'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }

    final cDoc = clean(sDoc);
    final cUser = clean(user.rawFullname ?? user.fullname);
    if (cDoc.isEmpty || cUser.isEmpty) return false;
    if (cDoc == cUser || cDoc.contains(cUser) || cUser.contains(cDoc))
      return true;

    // Check individual significant word tokens (e.g. "Gayathri" matching "Dr. Gayathri" or "Gayathri Dr")
    final docWords = cDoc
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 3)
        .toSet();
    final userWords = cUser
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 3)
        .toSet();
    return docWords.intersection(userWords).isNotEmpty;
  }

  bool _isSameDay(String apptDateStr, DateTime date) {
    try {
      final trimmed = apptDateStr.trim().toLowerCase();
      if (trimmed == 'today' || trimmed.startsWith('today')) {
        final now = DateTime.now();
        return date.year == now.year &&
            date.month == now.month &&
            date.day == now.day;
      }
      final dt = DateFormatter.toDateTime(apptDateStr);
      if (dt != null) {
        return dt.year == date.year &&
            dt.month == date.month &&
            dt.day == date.day;
      }
      final cleanAppt = apptDateStr.replaceAll('-', '/').trim();
      final target = DateFormat('dd/MM/yyyy').format(date);
      if (cleanAppt == target || cleanAppt.startsWith(target)) return true;

      final targetDb = DateFormat('yyyy/MM/dd').format(date);
      if (cleanAppt == targetDb || cleanAppt.startsWith(targetDb)) return true;

      // Fallback parse
      final parts = cleanAppt.split('/');
      if (parts.length == 3) {
        if (parts[0].length == 4) {
          // yyyy/MM/dd
          final parsedDate = DateTime.tryParse(cleanAppt.replaceAll('/', '-'));
          if (parsedDate != null) {
            return parsedDate.day == date.day &&
                parsedDate.month == date.month &&
                parsedDate.year == date.year;
          }
        } else {
          // dd/MM/yyyy
          final day = int.tryParse(parts[0]);
          final month = int.tryParse(parts[1]);
          final year = int.tryParse(parts[2].split(' ')[0]);
          if (day != null && month != null && year != null) {
            return day == date.day && month == date.month && year == date.year;
          }
        }
      }
    } catch (_) {}
    return false;
  }

  Future<void> _fetchDoctorData() async {
    if (!mounted) return;
    UserModel? user = Provider.of<AuthProvider>(context, listen: false).user;
    if (user == null) {
      try {
        final cachedUser = await TokenService.getUser();
        if (cachedUser != null) {
          user = UserModel.fromJson(jsonDecode(cachedUser));
        }
      } catch (_) {}
    }

    if (user != null && user.role == 'Anaesthetist') {
      if (!mounted) return;
      setState(() => _isLoading = true);
      try {
        final cases = await _otController.fetchOtCases();
        if (mounted) {
          setState(() {
            _anaesthetistOtCases = cases;
            _isLoading = false;
          });
        }
      } catch (e) {
        debugPrint('Error fetching OT cases for Anaesthetist: $e');
        if (mounted) setState(() => _isLoading = false);
      }
      return;
    }

    final role = user?.role.toLowerCase() ?? '';
    final isAllowed =
        role == 'doctor' ||
        role == 'admin' ||
        role == 'super admin' ||
        (user?.hasPermission('conduct_consultations') ?? false) ||
        (user?.hasPermission('view_appointment') ?? false) ||
        (user?.hasPermission('book_appointment') ?? false);

    if (user != null && !isAllowed) {
      debugPrint(
        '[_fetchDoctorData] Bypassing fetch: user lacks doctor dashboard access',
      );
      if (mounted) {
        setState(() => _isLoading = false);
      }
      return;
    }
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final allAppointments = await _appointmentController.fetchAppointments();
      final currentUser =
          Provider.of<AuthProvider>(context, listen: false).user ?? user;

      if (mounted) {
        setState(() {
          _doctorAppointments = allAppointments.where((appt) {
            return _isDoctorMatch(appt, currentUser);
          }).toList();
          _isLoading = false;

          // If there are no appointments for today, but the doctor has appointments on other dates,
          // auto-reset _selectedDate to null so all records are immediately displayed!
          final hasTodayAppts = _doctorAppointments.any(
            (a) => _isSameDay(a.appointmentDate, DateTime.now()),
          );
          if (!hasTodayAppts &&
              _doctorAppointments.isNotEmpty &&
              _selectedDate != null) {
            _selectedDate = null;
          }
        });
      }

      if (!mounted) return;
      // Also fetch consultations
      _fetchConsultations();
    } catch (e) {
      debugPrint('Error fetching doctor data: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _startConsultation(AppointmentModel appointment) async {
    if (_isFutureAppointmentDate(appointment.appointmentDate)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Cannot start consultation before the appointment date',
            ),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
      }
      return;
    }

    if (appointment.id == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to start consultation for this appointment.'),
          ),
        );
      }
      return;
    }

    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Start Consultation'),
          content: Text(
            'Do you want to start consultation for ${appointment.patientName}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Start'),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    try {
      setState(() => _isLoading = true);
      await _appointmentController.updateStatus(
        appointment.id!,
        'In Consultation',
      );
      await _fetchDoctorData();
      if (!mounted) return;

      final updatedAppt = appointment.copyWith(status: 'In Consultation');
      setState(() => _activeAppointment = updatedAppt);
      context.go(AppRoutes.doctorDashboardConsultation, extra: updatedAppt);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _startSecondConsultation(AppointmentModel appointment) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Start Second Consultation'),
          content: Text(
            'Do you want to start a second consultation for ${appointment.patientName}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Start'),
            ),
          ],
        );
      },
    );
    if (confirm != true) return;

    try {
      setState(() => _isLoading = true);
      final newAppt = await _appointmentController.startSecondConsultation(
        appointment,
      );
      await _fetchDoctorData();
      if (!mounted) return;
      setState(() => _activeAppointment = newAppt);
      context.go(AppRoutes.doctorDashboardConsultation, extra: newAppt);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _resumeConsultation(AppointmentModel appointment) {
    if (_isFutureAppointmentDate(appointment.appointmentDate)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Cannot start consultation before the appointment date',
            ),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() => _activeAppointment = appointment);
    context.go(AppRoutes.doctorDashboardConsultation, extra: appointment);
  }

  Future<void> _fetchConsultations() async {
    if (!mounted) return;
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    if (user == null ||
        user.role == 'Anaesthetist' ||
        (user.role != 'Admin' && user.role != 'Doctor')) {
      debugPrint(
        '[_fetchConsultations] Bypassing fetch: user is null, Anaesthetist, or not Admin/Doctor',
      );
      if (mounted) {
        setState(() => _isLoadingConsultations = false);
      }
      return;
    }
    if (!mounted) return;
    setState(() => _isLoadingConsultations = true);
    try {
      final consultations = await _appointmentController.fetchConsultations();
      if (mounted) {
        setState(() {
          _consultations = consultations;
          _isLoadingConsultations = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching consultations: $e');
      if (mounted) setState(() => _isLoadingConsultations = false);
    }
  }

  final List<String> _monthNames = [
    '', // 1-indexed
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  Map<String, Map<int, Map<int, List<Map<String, dynamic>>>>>
  _getGroupedConsultationsByPatient() {
    final Map<String, Map<int, Map<int, List<Map<String, dynamic>>>>> grouped =
        {};
    for (var c in _consultations) {
      final String patientName = c['patient_name'] ?? 'Unknown Patient';
      final date = _getConsultationDateTime(c);
      final year = date.year;
      final month = date.month;

      grouped.putIfAbsent(patientName, () => {});
      grouped[patientName]!.putIfAbsent(year, () => {});
      grouped[patientName]![year]!.putIfAbsent(month, () => []);
      grouped[patientName]![year]![month]!.add(c);
    }
    return grouped;
  }

  void _navigateDoctorByIndex(int index) {
    if (!mounted) return;
    if (index == 0) {
      context.go(AppRoutes.doctorDashboard);
    } else if (index == 1) {
      context.go(AppRoutes.doctorPatients);
    } else if (index == 2) {
      context.go(AppRoutes.doctorProfile);
    } else if (index == 3) {
      context.go(AppRoutes.doctorIpd);
    } else if (index == 4) {
      context.go(AppRoutes.doctorOt);
    } else if (index == 5) {
      context.go(AppRoutes.doctorOt);
    } else if (index == 6) {
      context.go(AppRoutes.doctorLabReports);
    } else if (index == 7) {
      context.go(AppRoutes.doctorPatientRegistry);
    } else if (index == 8) {
      context.go(AppRoutes.doctorAppointments);
    } else if (index == 9) {
      context.go(AppRoutes.doctorAttendance);
    } else if (index == 10) {
      context.go(AppRoutes.doctorConsultationQueue);
    } else if (index == 11) {
      context.go(AppRoutes.doctorInsurance);
    } else {
      context.go(AppRoutes.doctorDashboard);
    }
  }

  Future<void> _handleDoctorBack() async {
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
      if (_activeAppointment != null) {
        final canLeave = await _confirmLeaveConsultation();
        if (!canLeave || !mounted) return;
        AppRouter.clearLastKnownDoctorAppointment();
        setState(() => _activeAppointment = null);
        if (_selectedIndex == 0) {
          context.go(AppRoutes.doctorDashboard);
        } else {
          context.go(AppRoutes.doctorPatients);
        }
        return;
      }
      if (_isEditingProfile) {
        setState(() => _isEditingProfile = false);
        context.go(AppRoutes.doctorProfile);
        return;
      }
      if (_tabHistory.isNotEmpty) {
        final prev = _tabHistory.removeLast();
        _isRestoringHistory = true;
        _navigateDoctorByIndex(prev);
        return;
      }
      if (_selectedIndex != 0) {
        _navigateDoctorByIndex(0);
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
    final user = Provider.of<AuthProvider>(context).user;
    final bool isAtRootDashboard =
        _selectedIndex == 0 && _activeAppointment == null && !_isEditingProfile;

    return PopScope(
      canPop: isAtRootDashboard,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        _handleDoctorBack();
      },
      child: Focus(
        focusNode: _mainFocusNode,
        autofocus: true,
        child: Scaffold(
          key: _scaffoldKey,
          backgroundColor: AppTheme.getBackgroundColor(context),
          drawer: isMobile ? Drawer(child: _buildSidebar(isMobile)) : null,
          floatingActionButton: null,
          body: SafeArea(
            bottom: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxHeight < 50 || constraints.maxWidth < 50) {
                  return const SizedBox.shrink();
                }
                return Row(
                  children: [
                    if (!isMobile) _buildSidebar(isMobile),
                    Expanded(
                      child: Column(
                        children: [
                          if (_selectedIndex != 0)
                            _buildHeader(
                              isMobile,
                              user?.rawFullname ?? 'Doctor',
                            ),
                          Expanded(child: _buildMainContent(isMobile)),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMainContent(bool isMobile) {
    if (_activeAppointment != null) {
      // Find existing consultation for this appointment if any
      final existingConsul = _consultations.firstWhere(
        (c) => c['appointment_id'] == _activeAppointment!.id,
        orElse: () => {},
      );

      return NewConsultationView(
        appointment: _activeAppointment!,
        initialConsultation: existingConsul.isNotEmpty ? existingConsul : null,
        onBack: () async {
          // Fetch fresh data BEFORE navigating so mounted checks inside them still pass
          if (mounted) {
            AppRouter.clearLastKnownDoctorAppointment();
            setState(() => _activeAppointment = null);
            // Await all refreshes before navigating so status is up-to-date
            await Future.wait([
              _fetchDoctorData(), // Refresh appointment list status (picks up Completed/Admitted)
              _fetchConsultations(), // Refresh consultations list
              _fetchLabReports(), // Refresh lab reports list
            ]);
          }
          if (mounted) {
            if (_selectedIndex == 0) {
              context.go(AppRoutes.doctorDashboard);
            } else {
              context.go(AppRoutes.doctorPatients);
            }
          }
        },
      );
    }

    final user = Provider.of<AuthProvider>(context, listen: false).user;
    final isAnaesthetist = user?.role == 'Anaesthetist';
    final isDoctor = user?.role == 'Doctor' || isAnaesthetist;

    switch (_selectedIndex) {
      case 0:
        return isAnaesthetist
            ? _buildAnaesthetistDashboardView(isMobile)
            : _buildDashboardView(isMobile);
      case 1:
        if (isDoctor ||
            (user?.hasPermission('conduct_consultations') ?? false)) {
          return _buildConsultationsView(isMobile);
        }
        return const AccessDeniedWidget();
      case 2:
        return _buildProfileView(isMobile);
      case 3:
        if (isDoctor || (user?.hasPermission('ipd_doctor_rounds') ?? false)) {
          return DoctorIPDManagementScreen(isMobile: isMobile);
        }
        return const AccessDeniedWidget();
      case 4:
        if (isDoctor ||
            (user?.hasPermission('ot_surgeries') ?? false) ||
            (user?.hasPermission('ot_anaesthesia_pac') ?? false) ||
            (user?.hasPermission('ot_who_checklist') ?? false)) {
          return OTManagementScreen(
            isMobile: isMobile,
            initialSelectedCase: _otInitialSelectedCase,
            initialTab: _otInitialTab,
          );
        }
        return const AccessDeniedWidget();
      case 5:
        if (isDoctor ||
            (user?.hasPermission('ot_surgeries') ?? false) ||
            (user?.hasPermission('ot_anaesthesia_pac') ?? false)) {
          return OTManagementScreen(
            isMobile: isMobile,
            initialSelectedCase: _otInitialSelectedCase,
            initialTab: 4,
          );
        }
        return const AccessDeniedWidget();
      case 6:
        if (isDoctor || (user?.hasPermission('view_lab_reports') ?? false)) {
          return _buildLabReportsView(isMobile);
        }
        return const AccessDeniedWidget();
      case 7:
        if (isDoctor || (user?.hasPermission('view_patients') ?? false)) {
          return PatientsView(
            patients: _dbPatients,
            isLoading: _isLoadingPatients,
            error: _patientError,
            onRefresh: _fetchPatients,
            onRegisterPatient: ([p]) {},
            onCompleteProfile: (p) {},
            onBookAppointment: (p) {},
          );
        }
        return const AccessDeniedWidget();
      case 8:
        if (isDoctor || (user?.hasPermission('book_appointment') ?? false)) {
          return const AppointmentsView();
        }
        return const AccessDeniedWidget();
      case 9:
        return MyAttendanceView(isMobile: isMobile);
      case 10:
        return ConsultationQueueView(isMobile: isMobile);
      case 11:
        return const InsuranceManagementScreen();
      default:
        return isAnaesthetist
            ? _buildAnaesthetistDashboardView(isMobile)
            : _buildDashboardView(isMobile);
    }
  }

  Future<void> _fetchAndViewConsultation(AppointmentModel appt) async {
    setState(() => _isLoading = true);
    try {
      final consultations = await _appointmentController
          .fetchConsultationsByPatient(appt.patientId);
      final consul = consultations.firstWhere(
        (c) => c['appointment_id'] == appt.id,
        orElse: () => {},
      );

      if (consul.isNotEmpty) {
        if (mounted) _showConsultationDetail(consul);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Consultation details not found')),
          );
        }
      }
    } catch (e) {
      debugPrint('Error fetching consultation: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchLabReports() async {
    if (!mounted) return;
    setState(() {
      _isLoadingLabReports = true;
    });
    try {
      final List<Map<String, dynamic>> requests = await LabController()
          .fetchLabRequests();
      if (mounted) {
        setState(() {
          _labReports = requests;
          _isLoadingLabReports = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading lab reports: $e');
      if (mounted) {
        setState(() {
          _isLoadingLabReports = false;
        });
      }
    }
  }

  Widget _buildConsultationsView(bool isMobile) {
    if (_isLoadingConsultations) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(40.0),
          child: CircularProgressIndicator(),
        ),
      );
    }

    final user = Provider.of<AuthProvider>(context, listen: false).user;

    // 1. Filter and deduplicate consultations for the current doctor (or all if admin)
    final seenConsultationIds = <dynamic>{};
    final doctorConsuls = _consultations.where((c) {
      if (!_isDoctorNameMatch(c['doctor_name'], user)) return false;
      final cid = c['id'];
      if (cid != null && !seenConsultationIds.add(cid)) return false;
      return true;
    }).toList();

    // 2. Filter consultations by Search Query (patient name, UHID, phone, symptoms, diagnosis, meds, etc.)
    final searchedConsuls = doctorConsuls.where((c) {
      if (_consultationSearchQuery.isEmpty) return true;
      final q = _consultationSearchQuery.toLowerCase().trim();
      final pName = (c['patient_name'] ?? '').toString().toLowerCase();
      final pPhone = (c['patient_phone'] ?? '').toString().toLowerCase();
      final pId = (c['patient_display_id'] ?? '').toString().toLowerCase();
      final symptoms = (c['symptoms'] ?? '').toString().toLowerCase();
      final diagnosis = (c['diagnosis'] ?? '').toString().toLowerCase();
      final dept = (c['department'] ?? '').toString().toLowerCase();
      final doc = (c['doctor_name'] ?? '').toString().toLowerCase();
      final notes = (c['notes'] ?? '').toString().toLowerCase();
      final history = (c['history'] ?? '').toString().toLowerCase();
      final date = _formatConsultationDateText(c).toLowerCase();
      final time = _formatConsultationTimeText(c).toLowerCase();
      final meds =
          (c['medications'] != null ? jsonEncode(c['medications']) : '')
              .toLowerCase();
      final lab = (c['lab_tests'] != null ? jsonEncode(c['lab_tests']) : '')
          .toLowerCase();

      return pName.contains(q) ||
          pPhone.contains(q) ||
          pId.contains(q) ||
          symptoms.contains(q) ||
          diagnosis.contains(q) ||
          dept.contains(q) ||
          doc.contains(q) ||
          notes.contains(q) ||
          history.contains(q) ||
          date.contains(q) ||
          time.contains(q) ||
          meds.contains(q) ||
          lab.contains(q);
    }).toList();

    // 3. Filter consultations by Period / Date Filter
    final now = DateTime.now();
    final filteredConsuls = searchedConsuls.where((c) {
      final dt = _getConsultationDateTime(c);

      // Custom picked date
      if (_consultationFilterDate != null) {
        return dt.year == _consultationFilterDate!.year &&
            dt.month == _consultationFilterDate!.month &&
            dt.day == _consultationFilterDate!.day;
      }

      if (_selectedConsultationPeriodFilter == 'Today') {
        return dt.year == now.year &&
            dt.month == now.month &&
            dt.day == now.day;
      } else if (_selectedConsultationPeriodFilter == 'This Week') {
        final monday = now.subtract(Duration(days: now.weekday - 1));
        final startOfWeek = DateTime(monday.year, monday.month, monday.day);
        final endOfWeek = startOfWeek.add(const Duration(days: 7));
        return !dt.isBefore(startOfWeek) && dt.isBefore(endOfWeek);
      } else if (_selectedConsultationPeriodFilter == 'This Month') {
        return dt.year == now.year && dt.month == now.month;
      } else if (_selectedConsultationPeriodFilter == 'This Year') {
        return dt.year == now.year;
      }
      return true; // 'All'
    }).toList();

    // 4. Group by patient
    final Map<String, List<Map<String, dynamic>>> patientMap = {};
    for (var c in filteredConsuls) {
      final pName = (c['patient_name'] ?? 'Unknown Patient').toString();
      patientMap.putIfAbsent(pName, () => []).add(c);
    }

    final sortedPatients = patientMap.keys.toList()..sort();

    // 5. Pagination
    final int totalPatients = sortedPatients.length;
    final int totalPages = totalPatients == 0
        ? 1
        : (totalPatients / _consultationsItemsPerPage).ceil();
    if (_consultationsCurrentPage >= totalPages && totalPages > 0) {
      _consultationsCurrentPage = totalPages - 1;
    }
    final int startIndex = totalPatients == 0
        ? 0
        : _consultationsCurrentPage * _consultationsItemsPerPage;
    final int endIndex = math.min(
      startIndex + _consultationsItemsPerPage,
      totalPatients,
    );
    final pagedPatients = totalPatients == 0
        ? <String>[]
        : sortedPatients.sublist(startIndex, endIndex);

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16.0 : 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 12,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'My Consultations',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'History of all consultations performed by you.',
                    style: TextStyle(
                      color: AppTheme.textSecondaryColor,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppTheme.primaryColor.withOpacity(0.2),
                  ),
                ),
                child: Text(
                  '${filteredConsuls.length} Consultation${filteredConsuls.length != 1 ? "s" : ""} • ${sortedPatients.length} Patient${sortedPatients.length != 1 ? "s" : ""}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Search & Filter Bar Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Search Row
                if (isMobile)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildConsultationSearchBar(isMobile: true),
                      const SizedBox(height: 10),
                      _buildConsultationDatePicker(isFullWidth: true),
                    ],
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: _buildConsultationSearchBar(isMobile: false),
                      ),
                      const SizedBox(width: 12),
                      _buildConsultationDatePicker(isFullWidth: false),
                    ],
                  ),
                const SizedBox(height: 14),

                // Period Filter Chips
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(
                          Icons.tune_outlined,
                          size: 14,
                          color: AppTheme.textSecondaryColor,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Period:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.textSecondaryColor,
                          ),
                        ),
                      ],
                    ),
                    ...[
                      'All',
                      'Today',
                      'This Week',
                      'This Month',
                      'This Year',
                    ].map((period) {
                      final isActive =
                          _selectedConsultationPeriodFilter == period &&
                          _consultationFilterDate == null;
                      return InkWell(
                        onTap: () {
                          setState(() {
                            _selectedConsultationPeriodFilter = period;
                            _consultationFilterDate = null;
                            _consultationsCurrentPage = 0;
                          });
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isActive
                                ? AppTheme.primaryColor
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isActive
                                  ? AppTheme.primaryColor
                                  : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Text(
                            period,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isActive
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color: isActive
                                  ? Colors.white
                                  : const Color(0xFF475569),
                            ),
                          ),
                        ),
                      );
                    }),
                    if (_consultationSearchQuery.isNotEmpty ||
                        _selectedConsultationPeriodFilter != 'All' ||
                        _consultationFilterDate != null)
                      TextButton.icon(
                        onPressed: () {
                          setState(() {
                            _consultationSearchQuery = '';
                            _consultationSearchController.clear();
                            _selectedConsultationPeriodFilter = 'All';
                            _consultationFilterDate = null;
                            _consultationsCurrentPage = 0;
                          });
                        },
                        icon: const Icon(
                          Icons.refresh,
                          size: 14,
                          color: AppTheme.logoRed,
                        ),
                        label: const Text(
                          'Reset',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.logoRed,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Patients List or Empty State
          if (_consultations.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(40.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.history_edu_outlined,
                      size: 64,
                      color: Colors.grey.withOpacity(0.3),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'No consultations found',
                      style: TextStyle(color: AppTheme.textSecondaryColor),
                    ),
                  ],
                ),
              ),
            )
          else if (sortedPatients.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(40.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.search_off_outlined,
                      size: 56,
                      color: Colors.grey.withOpacity(0.3),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'No consultations match your filter or search criteria',
                      style: TextStyle(
                        color: Color(0xFF334155),
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Try adjusting your search terms or resetting the date filter.',
                      style: TextStyle(
                        color: AppTheme.textSecondaryColor,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() {
                          _consultationSearchQuery = '';
                          _consultationSearchController.clear();
                          _selectedConsultationPeriodFilter = 'All';
                          _consultationFilterDate = null;
                          _consultationsCurrentPage = 0;
                        });
                      },
                      style: AppTheme.outlinedButton,
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('Reset Filters'),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: pagedPatients.length,
              itemBuilder: (context, pIndex) {
                final patientName = pagedPatients[pIndex];
                final patientConsuls = patientMap[patientName] ?? [];

                final Set<int> uniqueYears = {};
                for (var c in patientConsuls) {
                  final dt = _getConsultationDateTime(c);
                  uniqueYears.add(dt.year);
                }
                final sortedYears = uniqueYears.toList()
                  ..sort((a, b) => b.compareTo(a));

                // If this patient is expanded, calculate filtered consultations
                List<Map<String, dynamic>> filtered = [];
                if (_selectedPatientName == patientName) {
                  filtered = patientConsuls.where((c) {
                    final dt = _getConsultationDateTime(c);
                    final yr = dt.year;
                    if (_selectedConsultationYearFilter != 'All' &&
                        yr.toString() != _selectedConsultationYearFilter) {
                      return false;
                    }
                    return true;
                  }).toList();
                }

                final firstC = patientConsuls.isNotEmpty
                    ? patientConsuls.first
                    : null;
                final uhid = firstC?['patient_display_id'];
                final phone = firstC?['patient_phone'];

                return Card(
                  elevation: 0,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: AppTheme.borderColor.withOpacity(0.5),
                    ),
                  ),
                  child: Theme(
                    data: Theme.of(
                      context,
                    ).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      key: Key(
                        'patient_${patientName}_${_selectedPatientName == patientName}',
                      ),
                      initiallyExpanded: _selectedPatientName == patientName,
                      onExpansionChanged: (isExpanded) {
                        setState(() {
                          if (isExpanded) {
                            _selectedPatientName = patientName;
                            _selectedConsultationYearFilter = 'All';
                          } else if (_selectedPatientName == patientName) {
                            _selectedPatientName = null;
                          }
                        });
                      },
                      leading: CircleAvatar(
                        backgroundColor: AppTheme.primaryColor.withOpacity(0.1),
                        child: Text(
                          patientName.isNotEmpty
                              ? patientName[0].toUpperCase()
                              : 'P',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                      ),
                      title: Text(
                        patientName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2D3748),
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          runSpacing: 2,
                          children: [
                            Text(
                              '${patientConsuls.length} consultation${patientConsuls.length > 1 ? "s" : ""}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondaryColor,
                              ),
                            ),
                            if (uhid != null && uhid.toString().isNotEmpty)
                              Text(
                                '• ID: $uhid',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              ),
                            if (phone != null && phone.toString().isNotEmpty)
                              Text(
                                '• $phone',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              ),
                          ],
                        ),
                      ),
                      childrenPadding: const EdgeInsets.all(16.0),
                      expandedAlignment: Alignment.topLeft,
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(height: 1, color: AppTheme.borderColor),
                        const SizedBox(height: 16),
                        if (isMobile)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildMobileFilterChips(
                                patientConsuls,
                                sortedYears,
                              ),
                              const SizedBox(height: 16),
                              _buildSearchAndDetailsPanel(
                                filtered,
                                patientConsuls,
                                isMobile: true,
                              ),
                            ],
                          )
                        else
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 220,
                                child: _buildFilterSidebar(
                                  patientConsuls,
                                  sortedYears,
                                ),
                              ),
                              const SizedBox(width: 24),
                              Expanded(
                                child: _buildSearchAndDetailsPanel(
                                  filtered,
                                  patientConsuls,
                                  isMobile: false,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),

            // Pagination Controls
            if (sortedPatients.isNotEmpty)
              LayoutBuilder(
                builder: (context, constraints) {
                  final bool useStacked =
                      isMobile || constraints.maxWidth < 520;
                  return Container(
                    margin: const EdgeInsets.only(top: 8),
                    padding: EdgeInsets.symmetric(
                      horizontal: useStacked ? 12 : 16,
                      vertical: useStacked ? 8 : 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: useStacked
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                context.showingEntries(
                                  start: startIndex + 1,
                                  end: endIndex,
                                  total: totalPatients,
                                ),
                                style: const TextStyle(
                                  color: AppTheme.textSecondaryColor,
                                  fontSize: 12,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.chevron_left),
                                    padding: const EdgeInsets.all(4),
                                    constraints: const BoxConstraints(),
                                    splashRadius: 20,
                                    onPressed: _consultationsCurrentPage > 0
                                        ? () => setState(
                                            () => _consultationsCurrentPage--,
                                          )
                                        : null,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    context.pageOfTotal(
                                      _consultationsCurrentPage + 1,
                                      totalPages,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  IconButton(
                                    icon: const Icon(Icons.chevron_right),
                                    padding: const EdgeInsets.all(4),
                                    constraints: const BoxConstraints(),
                                    splashRadius: 20,
                                    onPressed:
                                        _consultationsCurrentPage <
                                            totalPages - 1
                                        ? () => setState(
                                            () => _consultationsCurrentPage++,
                                          )
                                        : null,
                                  ),
                                ],
                              ),
                            ],
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  context.showingEntries(
                                    start: startIndex + 1,
                                    end: endIndex,
                                    total: totalPatients,
                                  ),
                                  style: const TextStyle(
                                    color: AppTheme.textSecondaryColor,
                                    fontSize: 13,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.chevron_left),
                                    padding: const EdgeInsets.all(4),
                                    constraints: const BoxConstraints(),
                                    splashRadius: 20,
                                    onPressed: _consultationsCurrentPage > 0
                                        ? () => setState(
                                            () => _consultationsCurrentPage--,
                                          )
                                        : null,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    context.pageOfTotal(
                                      _consultationsCurrentPage + 1,
                                      totalPages,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    icon: const Icon(Icons.chevron_right),
                                    padding: const EdgeInsets.all(4),
                                    constraints: const BoxConstraints(),
                                    splashRadius: 20,
                                    onPressed:
                                        _consultationsCurrentPage <
                                            totalPages - 1
                                        ? () => setState(
                                            () => _consultationsCurrentPage++,
                                          )
                                        : null,
                                  ),
                                ],
                              ),
                            ],
                          ),
                  );
                },
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildConsultationSearchBar({bool isMobile = false}) {
    return Container(
      height: 42,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFCBD5E1), width: 1.0),
      ),
      child: TextField(
        controller: _consultationSearchController,
        decoration: InputDecoration(
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
          hintText: isMobile
              ? 'Search patient, UHID, symptoms...'
              : 'Search by patient name, UHID, phone, symptoms, diagnosis, meds...',
          hintStyle: const TextStyle(
            fontSize: 13,
            color: AppTheme.textSecondaryColor,
          ),
          prefixIcon: const Icon(
            Icons.search,
            size: 18,
            color: AppTheme.textSecondaryColor,
          ),
          suffixIcon: _consultationSearchQuery.isNotEmpty
              ? MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () {
                      _consultationSearchController.clear();
                    },
                    child: const Icon(
                      Icons.close,
                      size: 16,
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                )
              : null,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
          filled: false,
        ),
        style: const TextStyle(fontSize: 13),
      ),
    );
  }

  Widget _buildConsultationDatePicker({bool isFullWidth = false}) {
    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: _consultationFilterDate ?? DateTime.now(),
          firstDate: DateTime(2020),
          lastDate: DateTime(2101),
          builder: (context, child) {
            return Theme(
              data: Theme.of(context).copyWith(
                colorScheme: const ColorScheme.light(
                  primary: AppTheme.primaryColor,
                ),
              ),
              child: child!,
            );
          },
        );
        if (picked != null) {
          setState(() {
            _consultationFilterDate = picked;
            _selectedConsultationPeriodFilter = 'Custom';
            _consultationsCurrentPage = 0;
          });
        }
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 42,
        width: isFullWidth ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: _consultationFilterDate != null
              ? AppTheme.primaryColor.withOpacity(0.08)
              : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: _consultationFilterDate != null
                ? AppTheme.primaryColor
                : const Color(0xFFCBD5E1),
          ),
        ),
        child: Row(
          mainAxisAlignment: isFullWidth
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          mainAxisSize: isFullWidth ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Icon(
              Icons.calendar_today,
              size: 15,
              color: _consultationFilterDate != null
                  ? AppTheme.primaryColor
                  : AppTheme.textSecondaryColor,
            ),
            const SizedBox(width: 8),
            Text(
              _consultationFilterDate == null
                  ? 'Filter by Date'
                  : DateFormat('dd/MM/yyyy').format(_consultationFilterDate!),
              style: TextStyle(
                fontSize: 13,
                fontWeight: _consultationFilterDate != null
                    ? FontWeight.bold
                    : FontWeight.w500,
                color: _consultationFilterDate != null
                    ? AppTheme.primaryColor
                    : const Color(0xFF334155),
              ),
            ),
            if (_consultationFilterDate != null) ...[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () {
                  setState(() {
                    _consultationFilterDate = null;
                    _selectedConsultationPeriodFilter = 'All';
                    _consultationsCurrentPage = 0;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close,
                    size: 12,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMobileFilterChips(
    List<Map<String, dynamic>> patientConsuls,
    List<int> sortedYears,
  ) {
    final allCount = patientConsuls.length;
    final Map<int, int> yearCounts = {};
    for (var yr in sortedYears) {
      yearCounts[yr] = patientConsuls.where((c) {
        final dt = _getConsultationDateTime(c);
        return dt.year == yr;
      }).length;
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _buildPillFilterChip(
            label: 'All',
            count: allCount,
            isActive: _selectedConsultationYearFilter == 'All',
            onTap: () =>
                setState(() => _selectedConsultationYearFilter = 'All'),
          ),
          const SizedBox(width: 8),
          ...sortedYears.map((yr) {
            final count = yearCounts[yr] ?? 0;
            final label = yr.toString();
            return Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: _buildPillFilterChip(
                label: label,
                count: count,
                isActive: _selectedConsultationYearFilter == label,
                onTap: () =>
                    setState(() => _selectedConsultationYearFilter = label),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildPillFilterChip({
    required String label,
    required int count,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isActive ? AppTheme.primaryColor : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive ? AppTheme.primaryColor : const Color(0xFFCBD5E1),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 2,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                color: isActive ? Colors.white : const Color(0xFF2D3748),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: isActive
                    ? Colors.white.withOpacity(0.25)
                    : const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                count.toString(),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: isActive ? Colors.white : const Color(0xFF4A5568),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterSidebar(
    List<Map<String, dynamic>> patientConsuls,
    List<int> sortedYears,
  ) {
    final allCount = patientConsuls.length;
    final Map<int, int> yearCounts = {};
    for (var yr in sortedYears) {
      yearCounts[yr] = patientConsuls.where((c) {
        final dt = _getConsultationDateTime(c);
        return dt.year == yr;
      }).length;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            'FILTER',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppTheme.textSecondaryColor,
              letterSpacing: 1.0,
            ),
          ),
        ),
        const SizedBox(height: 8),
        _buildSidebarFilterItem(
          label: 'All',
          count: allCount,
          isActive: _selectedConsultationYearFilter == 'All',
          onTap: () {
            setState(() {
              _selectedConsultationYearFilter = 'All';
            });
          },
        ),
        ...sortedYears.map((yr) {
          final count = yearCounts[yr] ?? 0;
          final label = yr.toString();
          return _buildSidebarFilterItem(
            label: label,
            count: count,
            isActive: _selectedConsultationYearFilter == label,
            onTap: () {
              setState(() {
                _selectedConsultationYearFilter = label;
              });
            },
          );
        }).toList(),
      ],
    );
  }

  Widget _buildSidebarFilterItem({
    required String label,
    required int count,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(8),
          bottomRight: Radius.circular(8),
        ),
        border: isActive
            ? const Border(
                left: BorderSide(color: AppTheme.primaryColor, width: 4),
              )
            : null,
      ),
      child: Material(
        color: isActive ? const Color(0xFFF1F7FB) : Colors.transparent,
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(8),
          bottomRight: Radius.circular(8),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 2,
          ),
          title: Text(
            label,
            style: TextStyle(
              fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
              color: isActive ? AppTheme.primaryColor : const Color(0xFF2D3748),
              fontSize: 14,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isActive
                      ? AppTheme.primaryColor
                      : Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  count.toString(),
                  style: TextStyle(
                    color: isActive ? Colors.white : Colors.grey.shade700,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (!isActive) ...[
                const SizedBox(width: 8),
                const Icon(
                  Icons.chevron_right,
                  size: 14,
                  color: AppTheme.textSecondaryColor,
                ),
              ],
            ],
          ),
          onTap: onTap,
        ),
      ),
    );
  }

  Widget _buildSearchAndDetailsPanel(
    List<Map<String, dynamic>> filtered,
    List<Map<String, dynamic>> patientConsuls, {
    bool isMobile = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4.0),
          child: Row(
            children: const [
              Text(
                'Date & Time / Consultation Details',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryColor,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (filtered.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(40.0),
              child: Text(
                _consultationSearchQuery.isEmpty
                    ? 'No consultations recorded for this filter'
                    : 'No matching consultations found',
                style: const TextStyle(
                  color: AppTheme.textSecondaryColor,
                  fontSize: 13,
                ),
              ),
            ),
          )
        else
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final c = filtered[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFFCBD5E1),
                    width: 1.0,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Theme(
                  data: Theme.of(
                    context,
                  ).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    backgroundColor: Colors.white,
                    collapsedBackgroundColor: Colors.white,
                    iconColor: AppTheme.primaryColor,
                    collapsedIconColor: AppTheme.primaryColor,
                    title: Text(
                      '${_formatConsultationDateText(c)} / ${_formatConsultationTimeText(c)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E293B),
                        fontSize: 13,
                      ),
                    ),
                    childrenPadding: EdgeInsets.symmetric(
                      horizontal: isMobile ? 14 : 20,
                      vertical: isMobile ? 12 : 16,
                    ),
                    expandedAlignment: Alignment.topLeft,
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildConsultationDetailsGrid(c, index, patientConsuls),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildConsultationDetailsGrid(
    Map<String, dynamic> c,
    int index,
    List<Map<String, dynamic>> patientConsuls,
  ) {
    final doctor = c['doctor_name'] ?? 'General Practitioner';
    final dept = c['department'] ?? 'General Medicine';

    List medsList = [];
    if (c['medications'] != null) {
      if (c['medications'] is String) {
        try {
          medsList = jsonDecode(c['medications']);
        } catch (_) {}
      } else if (c['medications'] is List) {
        medsList = c['medications'];
      }
    }

    List labsList = [];
    if (c['lab_tests'] != null) {
      if (c['lab_tests'] is String) {
        try {
          labsList = jsonDecode(c['lab_tests']);
        } catch (_) {}
      } else if (c['lab_tests'] is List) {
        labsList = c['lab_tests'];
      }
    }

    final ref = c['referral'];
    Map? refMap;
    if (ref is Map) {
      refMap = ref;
    } else if (ref is String && ref.isNotEmpty) {
      try {
        final decoded = jsonDecode(ref);
        if (decoded is Map) refMap = decoded;
      } catch (_) {}
    }

    List? docsList;
    final docs = c['documents'];
    if (docs is List) {
      docsList = docs;
    } else if (docs is String && docs.isNotEmpty) {
      try {
        final decoded = jsonDecode(docs);
        if (decoded is List) docsList = decoded;
      } catch (_) {}
    }

    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildGridRow(
            'Doctor',
            doctor,
            customValueWidget: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  doctor,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2D3748),
                  ),
                ),
                Text(
                  '($dept)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.primaryColor,
                  ),
                ),
                _buildEditPencilButton(c),
              ],
            ),
            isHeader: true,
          ),
          const SizedBox(height: 12),
          if (c['symptoms'] != null && c['symptoms'].toString().isNotEmpty) ...[
            _buildGridRow('Problem', c['symptoms'].toString()),
            const SizedBox(height: 12),
          ],
          if (c['leading_questions'] != null &&
              c['leading_questions'].toString().isNotEmpty) ...[
            _buildGridRow(
              'Leading Questions',
              c['leading_questions'].toString(),
            ),
            const SizedBox(height: 12),
          ],
          if (c['history'] != null && c['history'].toString().isNotEmpty) ...[
            _buildGridRow('History', c['history'].toString()),
            const SizedBox(height: 12),
          ],
          if (c['examination'] != null &&
              c['examination'].toString().isNotEmpty) ...[
            _buildGridRow('Examination', c['examination'].toString()),
            const SizedBox(height: 12),
          ],
          if (c['family_history'] != null &&
              c['family_history'].toString().isNotEmpty) ...[
            _buildGridRow('Family History', c['family_history'].toString()),
            const SizedBox(height: 12),
          ],
          if (c['social'] != null && c['social'].toString().isNotEmpty) ...[
            _buildGridRow('Social History', c['social'].toString()),
            const SizedBox(height: 12),
          ],
          if (c['allergy'] != null && c['allergy'].toString().isNotEmpty) ...[
            _buildGridRow('Allergies', c['allergy'].toString()),
            const SizedBox(height: 12),
          ],
          if (c['procedure'] != null &&
              c['procedure'].toString().isNotEmpty) ...[
            _buildGridRow('Procedure', c['procedure'].toString()),
            const SizedBox(height: 12),
          ],
          if (c['diagnosis'] != null &&
              c['diagnosis'].toString().isNotEmpty) ...[
            _buildGridRow('Diagnosis', c['diagnosis'].toString()),
            const SizedBox(height: 12),
          ],
          if (c['plan'] != null && c['plan'].toString().isNotEmpty) ...[
            _buildGridRow('Plan', c['plan'].toString()),
            const SizedBox(height: 12),
          ],
          if (medsList.isNotEmpty) ...[
            _buildGridRow(
              'Medications',
              medsList
                  .map(
                    (m) => '${m['name']} - ${m['dosage']} (${m['frequency']})',
                  )
                  .join('\n'),
            ),
            const SizedBox(height: 12),
          ],
          if (labsList.isNotEmpty) ...[
            _buildGridRow(
              'Lab Tests',
              null,
              customValueWidget: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    labsList.join(', '),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2D3748),
                    ),
                  ),
                  if (c['lab_results'] != null &&
                      (c['lab_results'] as List).isNotEmpty) ...[
                    const SizedBox(height: 8),
                    ...(c['lab_results'] as List).map<Widget>((labReq) {
                      final status = labReq['status'] ?? 'Pending';
                      final testName = labReq['test_name'] ?? 'Test';

                      List params = [];
                      if (labReq['result_details'] != null) {
                        if (labReq['result_details'] is String) {
                          try {
                            params = jsonDecode(labReq['result_details']);
                          } catch (_) {}
                        } else if (labReq['result_details'] is List) {
                          params = labReq['result_details'];
                        }
                      }

                      final isCompleted = status == 'Completed';

                      return Container(
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF7FAFC),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    testName,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primaryColor,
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
                                    color: isCompleted
                                        ? Colors.green.shade50
                                        : Colors.orange.shade50,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    status,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: isCompleted
                                          ? Colors.green
                                          : Colors.orange,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (isCompleted && params.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              const Divider(height: 8),
                              const SizedBox(height: 4),
                              ...params.map<Widget>((p) {
                                final paramName = p['parameter'] ?? '';
                                final valStr =
                                    '${p['value'] ?? ''} ${p['unit'] ?? ''}'
                                        .trim();
                                final refRange =
                                    p['reference_range']?.toString().trim() ??
                                    '';
                                return Container(
                                  margin: const EdgeInsets.symmetric(
                                    vertical: 3.0,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: Colors.grey.shade200,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              paramName,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFF2D3748),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            valStr,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: AppTheme.primaryColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (refRange.isNotEmpty &&
                                          refRange != 'Normal') ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          'Ref: $refRange',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: Colors.grey.shade600,
                                            fontStyle: FontStyle.italic,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              }).toList(),
                            ],
                            if (isCompleted &&
                                labReq['remarks'] != null &&
                                labReq['remarks'].toString().isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Remarks: ${labReq['remarks']}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontStyle: FontStyle.italic,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              ),
                            ],
                            if (isCompleted &&
                                labReq['attachment_url'] != null &&
                                labReq['attachment_url']
                                    .toString()
                                    .trim()
                                    .isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Builder(
                                builder: (_) {
                                  final rawAtt = labReq['attachment_url']
                                      .toString()
                                      .trim();
                                  final lowerAtt = rawAtt.toLowerCase();
                                  final isRealUrl =
                                      lowerAtt.startsWith('http://') ||
                                      lowerAtt.startsWith('https://') ||
                                      lowerAtt.startsWith('/assets/') ||
                                      lowerAtt.startsWith('/api/');
                                  final lastSeg =
                                      Uri.tryParse(
                                        rawAtt,
                                      )?.pathSegments.lastOrNull ??
                                      rawAtt;
                                  final displayName = isRealUrl
                                      ? (lastSeg.toLowerCase() == 'pdf'
                                            ? '${(labReq['test_name'] ?? 'Lab').toString().replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}_Report_${labReq['id'] ?? ''}.pdf'
                                            : lastSeg.replaceFirst(
                                                RegExp(r'^\d{10,}_'),
                                                '',
                                              ))
                                      : rawAtt;
                                  return InkWell(
                                    onTap: isRealUrl
                                        ? () => showDocumentViewer(
                                            context,
                                            rawAtt,
                                            '${labReq['test_name'] ?? 'Lab'} Report',
                                            fileName: displayName,
                                          )
                                        : null,
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.attach_file,
                                          size: 12,
                                          color: isRealUrl
                                              ? AppTheme.primaryColor
                                              : Colors.red,
                                        ),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            isRealUrl
                                                ? 'View Report: $displayName'
                                                : 'Report: $displayName',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                              color: isRealUrl
                                                  ? AppTheme.primaryColor
                                                  : Colors.black87,
                                              decoration: isRealUrl
                                                  ? TextDecoration.underline
                                                  : null,
                                            ),
                                            overflow: TextOverflow.ellipsis,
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
                      );
                    }).toList(),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (refMap != null &&
              ((refMap['referred_doctor']?.toString().isNotEmpty ?? false) ||
                  (refMap['referred_department']?.toString().isNotEmpty ??
                      false) ||
                  (refMap['referral_notes']?.toString().isNotEmpty ??
                      false))) ...[
            _buildGridRow(
              'Referral',
              'To Doctor: ${refMap['referred_doctor'] ?? 'N/A'} • Dept: ${refMap['referred_department'] ?? 'N/A'}${refMap['referral_notes'] != null && refMap['referral_notes'].toString().isNotEmpty ? "\nNotes: " + refMap['referral_notes'] : ""}',
            ),
            const SizedBox(height: 12),
          ],
          if (docsList != null && docsList.isNotEmpty) ...[
            _buildGridRow(
              'Documents',
              null,
              customValueWidget: ConsultationDocumentsView(documents: docsList),
            ),
            const SizedBox(height: 12),
          ],
          if (c['comment'] != null && c['comment'].toString().isNotEmpty) ...[
            _buildGridRow('Comments', c['comment'].toString()),
            const SizedBox(height: 12),
          ],
          if (c['notes'] != null && c['notes'].toString().isNotEmpty) ...[
            _buildGridRow('Notes', c['notes'].toString()),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  Widget _buildGridRow(
    String label,
    String? value, {
    Widget? customValueWidget,
    bool isHeader = false,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isCompact = constraints.maxWidth < 650;
        if (isCompact) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 4.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isHeader
                        ? const Color(0xFF2D3748)
                        : AppTheme.primaryColor,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                customValueWidget ??
                    Text(
                      value ?? '',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isHeader
                            ? FontWeight.w600
                            : FontWeight.normal,
                        color: const Color(0xFF2D3748),
                      ),
                    ),
              ],
            ),
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 140,
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isHeader
                      ? const Color(0xFF2D3748)
                      : AppTheme.primaryColor,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child:
                  customValueWidget ??
                  Text(
                    value ?? '',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isHeader
                          ? FontWeight.w600
                          : FontWeight.normal,
                      color: const Color(0xFF2D3748),
                    ),
                  ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildEditPencilButton(Map<String, dynamic> c) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () {
          final appt = AppointmentModel(
            id: c['appointment_id'] is int
                ? c['appointment_id']
                : int.tryParse(c['appointment_id']?.toString() ?? ''),
            patientId: c['patient_id'] is int
                ? c['patient_id']
                : int.tryParse(c['patient_id']?.toString() ?? '') ?? 0,
            patientName: c['patient_name'] ?? _selectedPatientName ?? '',
            department: c['department'] ?? 'General',
            doctorName: c['doctor_name'] ?? '',
            appointmentDate: DateFormatter.toUi(c['appointment_date']),
            appointmentTime: c['appointment_time'] ?? '',
            patientPhone: c['patient_phone']?.toString(),
            patientGender: c['patient_gender']?.toString(),
            bloodPressureSystolic: c['blood_pressure_systolic'] is int
                ? c['blood_pressure_systolic']
                : int.tryParse(c['blood_pressure_systolic']?.toString() ?? ''),
            bloodPressureDiastolic: c['blood_pressure_diastolic'] is int
                ? c['blood_pressure_diastolic']
                : int.tryParse(c['blood_pressure_diastolic']?.toString() ?? ''),
            sugarLevel: c['sugar_level'] != null
                ? double.tryParse(c['sugar_level'].toString())
                : null,
            temperature: c['temperature'] != null
                ? double.tryParse(c['temperature'].toString())
                : null,
            reasonForVisit: c['reason_for_visit'] ?? c['symptoms'] ?? '',
            status: c['status'] ?? 'Completed',
            appointmentType: c['appointment_type'] ?? 'Routine',
          );

          context.go(AppRoutes.doctorConsultationsEdit, extra: appt);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: AppTheme.primaryColor.withOpacity(0.08),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: AppTheme.primaryColor.withOpacity(0.2),
              width: 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(Icons.edit_outlined, size: 13, color: AppTheme.primaryColor),
              SizedBox(width: 4),
              Text(
                'Edit',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatConsultationDate(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return 'Date N/A';
    try {
      DateTime? dt;
      if (dateStr.contains('/')) {
        final parts = dateStr.split('/');
        if (parts.length == 3) {
          dt = DateTime.tryParse('${parts[2]}-${parts[1]}-${parts[0]}');
        }
      } else {
        dt = DateTime.tryParse(dateStr);
      }
      if (dt == null) {
        final dbDate = DateFormatter.toDb(dateStr);
        dt = DateTime.tryParse(dbDate);
      }
      if (dt != null) {
        return DateFormat('dd-MMM-yyyy').format(dt);
      }
    } catch (_) {}
    return dateStr;
  }

  DateTime _getConsultationDateTime(Map<String, dynamic> c) {
    if (c['created_at'] != null && c['created_at'].toString().isNotEmpty) {
      try {
        return DateTime.parse(c['created_at'].toString()).toLocal();
      } catch (_) {}
    }
    return DateFormatter.toDateTime(c['appointment_date']) ?? DateTime.now();
  }

  String _formatConsultationDateText(Map<String, dynamic> c) {
    if (c['created_at'] != null && c['created_at'].toString().isNotEmpty) {
      try {
        final dt = DateTime.parse(c['created_at'].toString()).toLocal();
        return DateFormat('dd-MMM-yyyy').format(dt);
      } catch (_) {}
    }
    return _formatConsultationDate(c['appointment_date']);
  }

  String _formatConsultationTimeText(Map<String, dynamic> c) {
    if (c['created_at'] != null && c['created_at'].toString().isNotEmpty) {
      try {
        final dt = DateTime.parse(c['created_at'].toString()).toLocal();
        return DateFormat('hh:mm a').format(dt);
      } catch (_) {}
    }
    return c['appointment_time'] ?? '—';
  }

  void _showConsultationDetail(Map<String, dynamic> consultation) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Consultation: ${consultation['patient_name']}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow(
                'Symptoms',
                consultation['symptoms'] ?? 'None recorded',
                Icons.sick_outlined,
              ),
              _buildDetailRow(
                'Leading Questions',
                consultation['leading_questions'] ?? 'None recorded',
                Icons.question_answer_outlined,
              ),
              _buildDetailRow(
                'Diagnosis',
                consultation['diagnosis'] ?? 'None recorded',
                Icons.biotech_outlined,
              ),
              _buildDetailRow(
                'Plan',
                consultation['plan'] ?? 'None recorded',
                Icons.assignment_outlined,
              ),
              _buildDetailRow(
                'Notes',
                consultation['notes'] ?? 'None recorded',
                Icons.note_alt_outlined,
              ),
              const SizedBox(height: 16),
              const Text(
                'Medications:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (consultation['medications'] != null)
                ...(consultation['medications'] as List)
                    .map(
                      (m) => Padding(
                        padding: const EdgeInsets.only(bottom: 4.0),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.circle,
                              size: 6,
                              color: AppTheme.primaryColor,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${m['name']} - ${m['dosage']} (${m['frequency']})',
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList()
              else
                const Text('No medications prescribed'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F7FF), // Very light blue tint
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: const Color(0xFF0F5A8E)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: Color(0xFF718096), // Muted grey-blue
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2D3748), // Darker primary text
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveProfile() async {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    if (user?.role == 'Doctor') {
      final isScheduleValid =
          _availableDays != null && _availableDays!.isNotEmpty;
      final isFormValid = _profileFormKey.validateAndScroll();

      if (!isFormValid || !isScheduleValid) {
        setState(() {
          _profileAutovalidateMode = AutovalidateMode.onUserInteraction;
          if (!isScheduleValid) {
            _scheduleError = 'Please select at least one available day';
          }
        });
        return;
      }
    }

    final bioText = _bioController.text.trim();
    if (bioText.isNotEmpty) {
      if (!RegExp(r'[a-zA-Z]').hasMatch(bioText)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Bio / Professional Summary must contain letters and cannot consist only of special characters or numbers.',
            ),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
        return;
      }
      if (!RegExp(r'^[a-zA-Z0-9\s.,\-]+$').hasMatch(bioText)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Special characters are not allowed in Bio / Professional Summary.',
            ),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
        return;
      }
      if (bioText.length > 255) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Bio / Professional Summary cannot exceed 255 characters.',
            ),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
        return;
      }
    }

    // Auto-calculate weekly off days: any day not selected as available is automatically a weekly off day
    final allDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    _weeklyOffDays = allDays
        .where((day) => !(_availableDays ?? []).contains(day))
        .toList();

    setState(() => _isLoading = true);
    try {
      final updatedUser = await _doctorController.updateProfile(
        fullname: _nameController.text,
        mobile: _mobileController.text,
        medicalLicense: _licenseController.text,
        qualification: _qualController.text,
        experience: _expController.text,
        bio: _bioController.text,
        patientsAttended: _patientsController.text,
        availableDays: _availableDays ?? [],
        slotStartTime: _slotStartController.text,
        slotEndTime: _slotEndController.text,
        slotDuration: _slotDurationController.text,
        weeklyOffDays: _weeklyOffDays ?? [],
        specificLeaveDates: _specificLeaveDates ?? [],
        clinicName: _clinicNameController.text,
        clinicLocation: _clinicLocationController.text,
        consultationFee: _consultationFeeController.text,
        areasOfExpertise: _areasOfExpertiseController.text,
      );

      if (mounted) {
        Provider.of<AuthProvider>(
          context,
          listen: false,
        ).updateUser(updatedUser);
        setState(() {});
        GoRouter.of(context).go(AppRoutes.doctorProfile);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Profile updated successfully!',
              style: TextStyle(color: Colors.white),
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error saving profile: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _buildProfileView(bool isMobile) {
    if (_isEditingProfile) {
      return _buildProfileEditView(isMobile);
    } else {
      return _buildProfileDisplayView(isMobile);
    }
  }

  Widget _buildProfileDisplayView(bool isMobile) {
    final user = Provider.of<AuthProvider>(context).user;
    const sectionSpacing = SizedBox(height: 24);

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16.0 : 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'My Profile',
                      style: Theme.of(
                        context,
                      ).textTheme.displayLarge?.copyWith(fontSize: 24),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Overview of your medical practice and settings',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppTheme.textSecondaryColor,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () =>
                          GoRouter.of(context).go(AppRoutes.doctorProfileEdit),
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 18,
                        color: Colors.white,
                      ),
                      label: const Text(
                        'Edit Profile',
                        style: TextStyle(color: Colors.white),
                      ),
                      style: AppTheme.primaryButton.copyWith(
                        backgroundColor: MaterialStateProperty.all(
                          AppTheme.logoRed,
                        ),
                        minimumSize: MaterialStateProperty.all(
                          const Size(double.infinity, 44),
                        ),
                      ),
                    ),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'My Profile',
                          style: Theme.of(context).textTheme.displayLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Overview of your medical practice and settings',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppTheme.textSecondaryColor),
                        ),
                      ],
                    ),
                    ElevatedButton.icon(
                      onPressed: () =>
                          GoRouter.of(context).go(AppRoutes.doctorProfileEdit),
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 18,
                        color: Colors.white,
                      ),
                      label: const Text(
                        'Edit Profile',
                        style: TextStyle(color: Colors.white),
                      ),
                      style: AppTheme.primaryButton.copyWith(
                        backgroundColor: MaterialStateProperty.all(
                          AppTheme.logoRed,
                        ),
                        minimumSize: MaterialStateProperty.all(
                          const Size(0, 48),
                        ),
                      ),
                    ),
                  ],
                ),
          const SizedBox(height: 32),

          // ── Primary Information Card (Name, Email, Bio) ────────────────
          Container(
            padding: EdgeInsets.all(isMobile ? 16 : AppTheme.paddingLarge),
            decoration: AppTheme.cardDecoration,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final bool isVeryNarrow = constraints.maxWidth < 450;
                    if (isVeryNarrow) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Center(
                            child: Container(
                              width: 90,
                              height: 90,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    AppTheme.primaryColor,
                                    Color(0xFF1E3A8A),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: AppTheme.primaryColor.withOpacity(
                                      0.3,
                                    ),
                                    blurRadius: 15,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Text(
                                  user?.rawFullname?.isNotEmpty == true
                                      ? user!.rawFullname![0].toUpperCase()
                                      : 'D',
                                  style: const TextStyle(
                                    fontSize: 38,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            user?.rawFullname ?? 'Doctor',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF2D3748),
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (user?.specialization != null)
                            Text(
                              user!.specialization!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFF718096),
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          const SizedBox(height: 2),
                          Text(
                            user?.role ?? 'Doctor',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFFC53030),
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Center(child: ProfilePunchActionsBar()),
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                AppTheme.primaryColor,
                                Color(0xFF1E3A8A),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.primaryColor.withOpacity(0.3),
                                blurRadius: 15,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Center(
                            child: Text(
                              user?.rawFullname?.isNotEmpty == true
                                  ? user!.rawFullname![0].toUpperCase()
                                  : 'D',
                              style: const TextStyle(
                                fontSize: 44,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 24),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user?.rawFullname ?? 'Doctor',
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF2D3748),
                                ),
                              ),
                              const SizedBox(height: 4),
                              if (user?.specialization != null)
                                Text(
                                  user!.specialization!,
                                  style: const TextStyle(
                                    color: Color(0xFF718096),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              const SizedBox(height: 2),
                              Text(
                                user?.role ?? 'Doctor',
                                style: const TextStyle(
                                  color: Color(0xFFC53030),
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        const ProfilePunchActionsBar(),
                      ],
                    );
                  },
                ),
                if (user?.bio != null && user!.bio!.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  const Divider(height: 1, color: Color(0xFFE2E8F0)),
                  const SizedBox(height: 24),
                  const SizedBox(height: 20),
                  _buildDetailRow(
                    'Full Name',
                    user?.rawFullname ?? '-',
                    Icons.person_outline,
                  ),
                  _buildDetailRow(
                    'Staff ID',
                    user?.staffUniqueId ?? '-',
                    Icons.badge_outlined,
                  ),
                  _buildDetailRow(
                    'Email Address',
                    user?.email ?? '-',
                    Icons.alternate_email,
                  ),
                  _buildDetailRow(
                    'Mobile Number',
                    user?.mobile ?? '-',
                    Icons.phone_android_outlined,
                  ),
                  _buildDetailRow(
                    'Bio Summary',
                    user?.bio ?? '-',
                    Icons.description_outlined,
                  ),
                ] else ...[
                  const SizedBox(height: 24),
                  const Divider(height: 1, color: Color(0xFFE2E8F0)),
                  const SizedBox(height: 20),
                  _buildDetailRow(
                    'Full Name',
                    user?.rawFullname ?? '-',
                    Icons.person_outline,
                  ),
                  _buildDetailRow(
                    'Staff ID',
                    user?.staffUniqueId ?? '-',
                    Icons.badge_outlined,
                  ),
                  _buildDetailRow(
                    'Email Address',
                    user?.email ?? '-',
                    Icons.alternate_email,
                  ),
                  _buildDetailRow(
                    'Mobile Number',
                    user?.mobile ?? '-',
                    Icons.phone_android_outlined,
                  ),
                ],
              ],
            ),
          ),
          sectionSpacing,

          // ── Details Grid ────────────────────────────────
          if (isMobile) ...[
            _buildInfoCard('Professional Info', [
              _buildDetailRow(
                'Specialization',
                user?.specialization ?? '-',
                Icons.medical_services_outlined,
              ),
              _buildDetailRow(
                'Qualification',
                user?.qualification ?? '-',
                Icons.school_outlined,
              ),
              _buildDetailRow(
                'Medical License',
                user?.medicalLicense ?? '-',
                Icons.badge_outlined,
              ),
              _buildDetailRow(
                'Experience',
                user?.experience == null || user?.experience == '0'
                    ? '-'
                    : '${user!.experience} years',
                Icons.work_history_outlined,
              ),
            ]),
            if (user?.role != 'Anaesthetist') ...[
              sectionSpacing,
              _buildInfoCard('Availability', [
                _buildDetailRow(
                  'Available Days',
                  (user?.availableDays == null || user!.availableDays!.isEmpty)
                      ? '-'
                      : user!.availableDays!.join(', '),
                  Icons.calendar_month_outlined,
                ),
                _buildDetailRow(
                  'Consultation Hours',
                  '${user?.slotStartTime ?? "-"} to ${user?.slotEndTime ?? "-"}',
                  Icons.access_time_rounded,
                ),
                _buildDetailRow(
                  'Slot Duration',
                  user?.slotDuration ?? '-',
                  Icons.timer_outlined,
                ),
                _buildDetailRow(
                  'Weekly Off',
                  (user?.weeklyOffDays ?? []).isEmpty
                      ? '-'
                      : user!.weeklyOffDays!.join(', '),
                  Icons.event_busy_outlined,
                ),
              ]),
              sectionSpacing,
              _buildInfoCard('Clinic Details', [
                _buildDetailRow(
                  'Clinic Name',
                  user?.clinicName ?? '-',
                  Icons.business_outlined,
                ),
                _buildDetailRow(
                  'Location',
                  user?.clinicLocation ?? '-',
                  Icons.location_on_outlined,
                ),
                _buildDetailRow(
                  'Consultation Fee',
                  user?.consultationFee == null || user?.consultationFee == '0'
                      ? '-'
                      : '₹${user!.consultationFee}',
                  Icons.payments_outlined,
                ),
              ]),
            ],
          ] else ...[
            if (user?.role == 'Anaesthetist')
              _buildInfoCard('Professional Info', [
                _buildDetailRow(
                  'Specialization',
                  user?.specialization ?? '-',
                  Icons.medical_services_outlined,
                ),
                _buildDetailRow(
                  'Qualification',
                  user?.qualification ?? '-',
                  Icons.school_outlined,
                ),
                _buildDetailRow(
                  'Medical License',
                  user?.medicalLicense ?? '-',
                  Icons.badge_outlined,
                ),
                _buildDetailRow(
                  'Experience',
                  user?.experience == null || user?.experience == '0'
                      ? '-'
                      : '${user!.experience} years',
                  Icons.work_history_outlined,
                ),
              ])
            else ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _buildInfoCard('Professional Info', [
                      _buildDetailRow(
                        'Specialization',
                        user?.specialization ?? '-',
                        Icons.medical_services_outlined,
                      ),
                      _buildDetailRow(
                        'Qualification',
                        user?.qualification ?? '-',
                        Icons.school_outlined,
                      ),
                      _buildDetailRow(
                        'Medical License',
                        user?.medicalLicense ?? '-',
                        Icons.badge_outlined,
                      ),
                      _buildDetailRow(
                        'Experience',
                        user?.experience == null || user?.experience == '0'
                            ? '-'
                            : '${user!.experience} years',
                        Icons.work_history_outlined,
                      ),
                    ]),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: _buildInfoCard('Availability', [
                      _buildDetailRow(
                        'Available Days',
                        (user?.availableDays == null ||
                                user!.availableDays!.isEmpty)
                            ? '-'
                            : user!.availableDays!.join(', '),
                        Icons.calendar_month_outlined,
                      ),
                      _buildDetailRow(
                        'Consultation Hours',
                        '${user?.slotStartTime ?? "-"} to ${user?.slotEndTime ?? "-"}',
                        Icons.access_time_rounded,
                      ),
                      _buildDetailRow(
                        'Slot Duration',
                        user?.slotDuration ?? '-',
                        Icons.timer_outlined,
                      ),
                      _buildDetailRow(
                        'Weekly Off',
                        (user?.weeklyOffDays ?? []).isEmpty
                            ? '-'
                            : user!.weeklyOffDays!.join(', '),
                        Icons.event_busy_outlined,
                      ),
                      _buildDetailRow(
                        'Specific Leave Dates',
                        (user?.specificLeaveDates == null ||
                                user!.specificLeaveDates!.isEmpty)
                            ? '-'
                            : user!.specificLeaveDates!.join(', '),
                        Icons.calendar_today_outlined,
                      ),
                    ]),
                  ),
                ],
              ),
              sectionSpacing,
              _buildInfoCard('Clinic Details', [
                Row(
                  children: [
                    Expanded(
                      child: _buildDetailRow(
                        'Clinic Name',
                        user?.clinicName ?? '-',
                        Icons.business_outlined,
                      ),
                    ),
                    Expanded(
                      child: _buildDetailRow(
                        'Location',
                        user?.clinicLocation ?? '-',
                        Icons.location_on_outlined,
                      ),
                    ),
                    Expanded(
                      child: _buildDetailRow(
                        'Consultation Fee',
                        user?.consultationFee == null ||
                                user?.consultationFee == '0'
                            ? '-'
                            : '₹${user!.consultationFee}',
                        Icons.payments_outlined,
                      ),
                    ),
                  ],
                ),
              ]),
            ],
          ],
          const SizedBox(height: 48),
        ],
      ),
    );
  }

  Widget _buildInfoCard(String title, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F5A8E),
            ),
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),
          const SizedBox(height: 24),
          ...children,
        ],
      ),
    );
  }

  Widget _buildProfileEditView(bool isMobile) {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    final hasTimings =
        user?.role != 'Doctor' ||
        (user?.doctorProfile?.slotStartTime != null &&
            user!.doctorProfile!.slotStartTime!.isNotEmpty &&
            user.doctorProfile?.slotEndTime != null &&
            user.doctorProfile!.slotEndTime!.isNotEmpty &&
            user.doctorProfile?.slotDuration != null &&
            user.doctorProfile!.slotDuration!.isNotEmpty &&
            user.doctorProfile?.availableDays != null &&
            user.doctorProfile!.availableDays!.isNotEmpty);
    const sectionSpacing = SizedBox(height: 24);
    const fieldSpacing = SizedBox(height: 16);

    Widget sectionCard(
      String number,
      String title,
      Color accentColor,
      List<Widget> fields,
    ) {
      return Container(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
          border: Border.all(color: accentColor.withOpacity(0.1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: accentColor.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      number,
                      style: TextStyle(
                        color: accentColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(height: 1),
            const SizedBox(height: 24),
            ...fields,
          ],
        ),
      );
    }

    final allDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return StatefulBuilder(
      builder: (context, setLocalState) {
        _availableDays ??= [];
        _weeklyOffDays ??= [];
        _specificLeaveDates ??= [];
        return Form(
          key: _profileFormKey,
          autovalidateMode: _profileAutovalidateMode,
          child: SingleChildScrollView(
            padding: EdgeInsets.all(isMobile ? 16.0 : 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hasTimings || user?.role != 'Doctor') ...[
                  InkWell(
                    onTap: () =>
                        GoRouter.of(context).go(AppRoutes.doctorProfile),
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.arrow_back,
                            color: AppTheme.primaryColor,
                            size: 16,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Back to Profile',
                            style: TextStyle(
                              color: AppTheme.primaryColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                if (!hasTimings && user?.role == 'Doctor') ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF5F5),
                      border: Border.all(color: const Color(0xFFFEB2B2)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: Color(0xFFC53030),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Please configure your consultation start time, end time, and slot duration. These settings are required so nurses can book appointments for you.',
                            style: TextStyle(
                              color: Color(0xFF9B2C2C),
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                const Text(
                  'Update Profile',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Modify your professional details and availability',
                  style: const TextStyle(color: Colors.black, fontSize: 14),
                ),
                const SizedBox(height: 32),

                // ── Basic Info Container ────────────────────────
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 84,
                            height: 84,
                            decoration: const BoxDecoration(
                              color: AppTheme.primaryColor,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                user?.rawFullname?.isNotEmpty == true
                                    ? user!.rawFullname![0].toUpperCase()
                                    : 'D',
                                style: const TextStyle(
                                  fontSize: 36,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 20),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user?.rawFullname ?? 'Doctor',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textPrimaryColor,
                                ),
                              ),
                              if (user?.staffUniqueId != null &&
                                  user!.staffUniqueId!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  user!.staffUniqueId!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondaryColor,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                              if (user?.specialization?.isNotEmpty == true) ...[
                                const SizedBox(height: 2),
                                Text(
                                  user!.specialization!,
                                  style: const TextStyle(
                                    color: AppTheme.textSecondaryColor,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 2),
                              Text(
                                (user?.role != null && user!.role.isNotEmpty)
                                    ? user.role
                                    : 'Doctor',
                                style: const TextStyle(
                                  color: Color(0xFFC53030),
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      if (isMobile) ...[
                        _buildProfileTextField(
                          'Full Name',
                          _nameController,
                          Icons.person_outline,
                          isReadOnly: true,
                          isRequired: false,
                        ),
                        fieldSpacing,
                        _buildProfileTextField(
                          'Email Address',
                          _emailController,
                          Icons.email_outlined,
                          isReadOnly: true,
                          isRequired: false,
                        ),
                        fieldSpacing,
                        _buildProfileTextField(
                          'Mobile Number',
                          _mobileController,
                          Icons.phone_android_outlined,
                          isNumeric: true,
                          maxLength: 10,
                          isReadOnly: true,
                          isRequired: false,
                        ),
                      ] else
                        Row(
                          children: [
                            Expanded(
                              child: _buildProfileTextField(
                                'Full Name',
                                _nameController,
                                Icons.person_outline,
                                isReadOnly: true,
                                isRequired: false,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _buildProfileTextField(
                                'Email Address',
                                _emailController,
                                Icons.email_outlined,
                                isReadOnly: true,
                                isRequired: false,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _buildProfileTextField(
                                'Mobile Number',
                                _mobileController,
                                Icons.phone_android_outlined,
                                isNumeric: true,
                                maxLength: 10,
                                isReadOnly: true,
                                isRequired: false,
                              ),
                            ),
                          ],
                        ),
                      const SizedBox(height: 24),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          RichText(
                            text: const TextSpan(
                              children: [
                                TextSpan(
                                  text: 'Bio / Professional Summary',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                ),
                                TextSpan(
                                  text: ' *',
                                  style: TextStyle(
                                    color: Colors.red,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _bioController,
                            focusNode: _bioFocusNode,
                            maxLines: 3,
                            maxLength: 255,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[a-zA-Z0-9\s.,\-]'),
                              ),
                            ],
                            style: const TextStyle(
                              color: AppTheme.textPrimaryColor,
                              fontWeight: FontWeight.normal,
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return context.tr(
                                  'enter_bio_summary',
                                  fallback:
                                      'Please enter your bio / professional summary',
                                );
                              }
                              if (!RegExp(r'[a-zA-Z]').hasMatch(value)) {
                                return 'Bio must contain letters and cannot consist only of special characters or numbers';
                              }
                              if (!RegExp(
                                r'^[a-zA-Z0-9\s.,\-]+$',
                              ).hasMatch(value)) {
                                return 'Special characters are not allowed';
                              }
                              if (value.trim().length > 255) {
                                return 'Bio cannot exceed 255 characters';
                              }
                              return null;
                            },
                            decoration: InputDecoration(
                              counterText: '',
                              hintText: context.tr(
                                'bio_summary_hint',
                                fallback:
                                    'Share a brief summary of your expertise...',
                              ),
                              hintStyle: const TextStyle(
                                color: Colors.grey,
                                fontSize: 14,
                              ),
                              fillColor: AppTheme.backgroundColor,
                              filled: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: Colors.grey.withOpacity(0.2),
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: Colors.grey.withOpacity(0.2),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                sectionSpacing,

                // ── Section 1: Professional Details ─────────────────
                sectionCard('1', 'Professional Details', const Color(0xFF0D5D9A), [
                  if (isMobile) ...[
                    _buildProfileTextField(
                      'Qualification (MBBS, MD, etc.)',
                      _qualController,
                      Icons.school_outlined,
                      maxLength: 30,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[a-zA-Z .,()]'),
                        ),
                      ],
                      isRequired: true,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your qualification';
                        }
                        if (value.trim().length > 30) {
                          return 'Qualification cannot exceed 30 characters';
                        }
                        if (!RegExp(r'[a-zA-Z]').hasMatch(value)) {
                          return 'Qualification must contain valid letters';
                        }
                        return null;
                      },
                      focusNode: _qualFocusNode,
                    ),
                    fieldSpacing,
                    _buildProfileTextField(
                      'Specialization',
                      _specController,
                      Icons.medical_services_outlined,
                      isReadOnly: true,
                      isRequired: false,
                    ),
                    fieldSpacing,
                    _buildProfileTextField(
                      'Medical Registration Number',
                      _licenseController,
                      Icons.badge_outlined,
                      maxLength: 20,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[a-zA-Z0-9/\-]'),
                        ),
                      ],
                      isRequired: true,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your medical registration number';
                        }
                        return null;
                      },
                      focusNode: _licenseFocusNode,
                    ),
                    fieldSpacing,
                    _buildProfileTextField(
                      'Total Experience (years)',
                      _expController,
                      Icons.work_outline,
                      isNumeric: true,
                      maxLength: 2,
                      isRequired: true,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your total experience';
                        }
                        return null;
                      },
                      focusNode: _expFocusNode,
                    ),
                    fieldSpacing,
                    _buildProfileTextField(
                      'Areas of Expertise (comma-separated)',
                      _areasOfExpertiseController,
                      Icons.star_outline,
                      maxLength: 100,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[a-zA-Z ,]'),
                        ),
                      ],
                      isRequired: true,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your areas of expertise';
                        }
                        return null;
                      },
                      focusNode: _areasOfExpertiseFocusNode,
                    ),
                    fieldSpacing,
                    _buildProfileTextField(
                      'Number of Patients Attended',
                      _patientsController,
                      Icons.people_outline,
                      isNumeric: true,
                      maxLength: 6,
                      isRequired: true,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter the number of patients attended';
                        }
                        return null;
                      },
                      focusNode: _patientsFocusNode,
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: _buildProfileTextField(
                            'Qualification (MBBS, MD, etc.)',
                            _qualController,
                            Icons.school_outlined,
                            maxLength: 30,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[a-zA-Z .,()]'),
                              ),
                            ],
                            isRequired: true,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Please enter your qualification';
                              }
                              if (value.trim().length > 30) {
                                return 'Qualification cannot exceed 30 characters';
                              }
                              if (!RegExp(r'[a-zA-Z]').hasMatch(value)) {
                                return 'Qualification must contain valid letters';
                              }
                              return null;
                            },
                            focusNode: _qualFocusNode,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildProfileTextField(
                            'Specialization',
                            _specController,
                            Icons.medical_services_outlined,
                            isReadOnly: true,
                            isRequired: false,
                          ),
                        ),
                      ],
                    ),
                    fieldSpacing,
                    Row(
                      children: [
                        Expanded(
                          child: _buildProfileTextField(
                            'Medical Registration Number',
                            _licenseController,
                            Icons.badge_outlined,
                            maxLength: 20,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[a-zA-Z0-9/\-]'),
                              ),
                            ],
                            isRequired: true,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Please enter your medical registration number';
                              }
                              return null;
                            },
                            focusNode: _licenseFocusNode,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildProfileTextField(
                            'Total Experience (years)',
                            _expController,
                            Icons.work_outline,
                            isNumeric: true,
                            maxLength: 2,
                            isRequired: true,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Please enter your total experience';
                              }
                              return null;
                            },
                            focusNode: _expFocusNode,
                          ),
                        ),
                      ],
                    ),
                    fieldSpacing,
                    Row(
                      children: [
                        Expanded(
                          child: _buildProfileTextField(
                            'Areas of Expertise (comma-separated)',
                            _areasOfExpertiseController,
                            Icons.star_outline,
                            maxLength: 100,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[a-zA-Z ,]'),
                              ),
                            ],
                            isRequired: true,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Please enter your areas of expertise';
                              }
                              return null;
                            },
                            focusNode: _areasOfExpertiseFocusNode,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildProfileTextField(
                            'Number of Patients Attended',
                            _patientsController,
                            Icons.people_outline,
                            isNumeric: true,
                            maxLength: 6,
                            isRequired: true,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Please enter the number of patients attended';
                              }
                              return null;
                            },
                            focusNode: _patientsFocusNode,
                          ),
                        ),
                      ],
                    ),
                  ],
                ]),
                sectionSpacing,

                if (user?.role != 'Anaesthetist') ...[
                  // ── Section 2: Availability ───────────────────────
                  sectionCard('2', 'Availability', AppTheme.successColor, [
                    // Available / Leave Days chips
                    RichText(
                      text: const TextSpan(
                        children: [
                          TextSpan(
                            text: 'Weekly Schedule (Tap: Available ↔ Leave)',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                          ),
                          TextSpan(
                            text: ' *',
                            style: TextStyle(
                              color: Colors.red,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children:
                          ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'].map(
                            (day) {
                              final isAvailable =
                                  _availableDays?.contains(day) ?? false;

                              Color bgColor = isAvailable
                                  ? AppTheme.successColor
                                  : Colors.red.shade400;
                              Color borderColor = bgColor;
                              Color textColor = Colors.white;

                              return MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: GestureDetector(
                                  onTap: () => setLocalState(() {
                                    if (isAvailable) {
                                      _availableDays?.remove(day);
                                      (_weeklyOffDays ??= []).add(day);
                                    } else {
                                      _weeklyOffDays?.remove(day);
                                      (_availableDays ??= []).add(day);
                                    }
                                    if (_availableDays!.isNotEmpty) {
                                      _scheduleError = null;
                                    }
                                  }),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: bgColor,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(color: borderColor),
                                    ),
                                    child: Text(
                                      day,
                                      style: TextStyle(
                                        color: textColor,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ).toList(),
                    ),
                    if (_scheduleError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _scheduleError!,
                        style: const TextStyle(color: Colors.red, fontSize: 12),
                      ),
                    ],
                    fieldSpacing,
                    if (isMobile) ...[
                      _buildTimePickerField(
                        'Slot Start Time',
                        _slotStartController,
                        Icons.access_time_outlined,
                        isRequired: true,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please select start time';
                          }
                          return null;
                        },
                      ),
                      fieldSpacing,
                      _buildTimePickerField(
                        'Slot End Time',
                        _slotEndController,
                        Icons.access_time_filled,
                        isRequired: true,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please select end time';
                          }
                          return null;
                        },
                      ),
                      fieldSpacing,
                      _buildProfileTextField(
                        'Slot Duration (e.g. 15 min)',
                        _slotDurationController,
                        Icons.timelapse_outlined,
                        isRequired: true,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter slot duration';
                          }
                          final mins = _parseDuration(value);
                          if (mins == null) {
                            return 'Please enter a valid number (e.g. 15 mins)';
                          }
                          if (mins < 15) {
                            return 'Minimum value is 15 minutes (recommended value)';
                          }
                          if (mins > 59) {
                            return 'Maximum slot duration is 59 minutes';
                          }
                          return null;
                        },
                        focusNode: _slotDurationFocusNode,
                      ),
                    ] else
                      Row(
                        children: [
                          Expanded(
                            child: _buildTimePickerField(
                              'Slot Start Time',
                              _slotStartController,
                              Icons.access_time_outlined,
                              isRequired: true,
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Please select start time';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _buildTimePickerField(
                              'Slot End Time',
                              _slotEndController,
                              Icons.access_time_filled,
                              isRequired: true,
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Please select end time';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _buildProfileTextField(
                              'Slot Duration (e.g. 15 min)',
                              _slotDurationController,
                              Icons.timelapse_outlined,
                              isRequired: true,
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Please enter slot duration';
                                }
                                final mins = _parseDuration(value);
                                if (mins == null) {
                                  return 'Please enter a valid number (e.g. 15 mins)';
                                }
                                if (mins < 15) {
                                  return 'Minimum value is 15 minutes (recommended value)';
                                }
                                if (mins > 59) {
                                  return 'Maximum slot duration is 59 minutes';
                                }
                                return null;
                              },
                              focusNode: _slotDurationFocusNode,
                            ),
                          ),
                        ],
                      ),
                    fieldSpacing,

                    // ── Specific Leave Dates ────────────────────────
                    const Text(
                      'Specific Leave Dates — pick individual dates.',
                      style: TextStyle(fontSize: 12, color: Colors.black),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ...(_specificLeaveDates ?? []).map(
                          (d) => Chip(
                            label: Text(
                              d,
                              style: const TextStyle(fontSize: 12),
                            ),
                            backgroundColor: Colors.orange.shade50,
                            side: BorderSide(color: Colors.orange.shade200),
                            deleteIcon: const Icon(Icons.close, size: 14),
                            onDeleted: () => setLocalState(
                              () => _specificLeaveDates?.remove(d),
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: DateTime.now(),
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(
                                const Duration(days: 730),
                              ),
                            );
                            if (picked != null) {
                              final f =
                                  '${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}';
                              if (_specificLeaveDates?.contains(f) == false) {
                                setLocalState(
                                  () => (_specificLeaveDates ??= []).add(f),
                                );
                              }
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.backgroundColor,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: AppTheme.primaryColor.withOpacity(0.5),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.add,
                                  size: 15,
                                  color: AppTheme.primaryColor,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Add Date',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.primaryColor,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ]),
                  sectionSpacing,

                  // ── Section 3: Clinic / Hospital Mapping ──────────
                  sectionCard(
                    '3',
                    'Clinic / Hospital Details',
                    const Color(0xFF805AD5),
                    [
                      if (isMobile) ...[
                        _buildProfileTextField(
                          'Clinic / Hospital Name',
                          _clinicNameController,
                          Icons.local_hospital_outlined,
                          maxLength: 100,
                          isRequired: true,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please enter your clinic / hospital name';
                            }
                            return null;
                          },
                          focusNode: _clinicNameFocusNode,
                        ),
                        fieldSpacing,
                        _buildProfileTextField(
                          'Location',
                          _clinicLocationController,
                          Icons.location_on_outlined,
                          maxLength: 100,
                          isRequired: true,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please enter your location';
                            }
                            return null;
                          },
                          focusNode: _clinicLocationFocusNode,
                        ),
                        fieldSpacing,
                        _buildProfileTextField(
                          'Consultation Fee (₹)',
                          _consultationFeeController,
                          Icons.currency_rupee,
                          isNumeric: true,
                          maxLength: 5,
                          isRequired: true,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please enter your consultation fee';
                            }
                            final fee = int.tryParse(value);
                            if (fee == null || fee <= 0) {
                              return 'Please enter a valid fee';
                            }
                            return null;
                          },
                          focusNode: _consultationFeeFocusNode,
                        ),
                      ] else ...[
                        _buildProfileTextField(
                          'Clinic / Hospital Name',
                          _clinicNameController,
                          Icons.local_hospital_outlined,
                          maxLength: 100,
                          isRequired: true,
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Please enter your clinic / hospital name';
                            }
                            return null;
                          },
                          focusNode: _clinicNameFocusNode,
                        ),
                        fieldSpacing,
                        Row(
                          children: [
                            Expanded(
                              child: _buildProfileTextField(
                                'Location',
                                _clinicLocationController,
                                Icons.location_on_outlined,
                                maxLength: 100,
                                isRequired: true,
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Please enter your location';
                                  }
                                  return null;
                                },
                                focusNode: _clinicLocationFocusNode,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _buildProfileTextField(
                                'Consultation Fee (₹)',
                                _consultationFeeController,
                                Icons.currency_rupee,
                                isNumeric: true,
                                maxLength: 5,
                                isRequired: true,
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Please enter your consultation fee';
                                  }
                                  final fee = int.tryParse(value);
                                  if (fee == null || fee <= 0) {
                                    return 'Please enter a valid fee';
                                  }
                                  return null;
                                },
                                focusNode: _consultationFeeFocusNode,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                  sectionSpacing,
                ],

                sectionSpacing,

                // ── Section 6: Documents ──────────────────────────
                // sectionCard('6', 'Documents', AppTheme.primaryColor, [
                //   Container(
                //     width: double.infinity,
                //     padding: const EdgeInsets.all(20),
                //     decoration: BoxDecoration(
                //       color: AppTheme.primaryLight,
                //       borderRadius: BorderRadius.circular(10),
                //       border: Border.all(
                //         color: AppTheme.primaryColor.withOpacity(0.3),
                //         style: BorderStyle.solid,
                //       ),
                //     ),
                //     child: Column(
                //       children: [
                //         const Icon(
                //           Icons.upload_file_outlined,
                //           size: 36,
                //           color: AppTheme.primaryColor,
                //         ),
                //         const SizedBox(height: 8),
                //         const Text(
                //           'Registration Certificate',
                //           style: TextStyle(
                //             fontWeight: FontWeight.bold,
                //             fontSize: 14,
                //           ),
                //         ),
                //         const SizedBox(height: 4),
                //         const Text(
                //           'Upload your medical registration certificate for admin verification.',
                //           textAlign: TextAlign.center,
                //           style: TextStyle(
                //             color: AppTheme.textSecondaryColor,
                //             fontSize: 12,
                //           ),
                //         ),
                //         const SizedBox(height: 12),
                //         OutlinedButton.icon(
                //           onPressed: () {},
                //           icon: const Icon(Icons.attach_file, size: 18),
                //           label: const Text('Choose File'),
                //           style: OutlinedButton.styleFrom(
                //             foregroundColor: AppTheme.primaryColor,
                //             side: const BorderSide(color: AppTheme.primaryColor),
                //             shape: RoundedRectangleBorder(
                //               borderRadius: BorderRadius.circular(8),
                //             ),
                //           ),
                //         ),
                //       ],
                //     ),
                //   ),
                // ]),
                // sectionSpacing,

                // ── Save Button ───────────────────────────────────
                const SizedBox(height: 48),
                Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  runSpacing: 12,
                  children: [
                    if (hasTimings || user?.role != 'Doctor')
                      OutlinedButton(
                        onPressed: () =>
                            GoRouter.of(context).go(AppRoutes.doctorProfile),
                        style: AppTheme.cancelButton.copyWith(
                          minimumSize: MaterialStateProperty.all(
                            const Size(120, 48),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ElevatedButton(
                      onPressed: _isLoading ? null : _saveProfile,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.logoRed,
                        minimumSize: Size(isMobile ? 140 : 200, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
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
                          : const Text(
                              'Update Profile',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildProfileTextField(
    String label,
    TextEditingController controller,
    IconData icon, {
    bool isNumeric = false,
    bool isReadOnly = false,
    int? maxLength,
    List<TextInputFormatter>? inputFormatters,
    bool isRequired = false,
    String? Function(String?)? validator,
    FocusNode? focusNode,
  }) {
    // Determine effective formatters: caller-supplied > isNumeric default > none
    final effectiveFormatters =
        inputFormatters ??
        (isNumeric ? [FilteringTextInputFormatter.digitsOnly] : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
              if (isRequired)
                const TextSpan(
                  text: ' *',
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          focusNode: focusNode,
          keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
          readOnly: isReadOnly,
          maxLength: maxLength,
          inputFormatters: effectiveFormatters,
          mouseCursor: isReadOnly ? SystemMouseCursors.forbidden : null,
          validator: validator,
          style: TextStyle(
            color: isReadOnly
                ? AppTheme.textSecondaryColor.withOpacity(0.7)
                : AppTheme.textPrimaryColor,
            fontWeight: isReadOnly ? FontWeight.w500 : FontWeight.normal,
          ),
          decoration: InputDecoration(
            counterText: '',
            hintText: label,
            hintStyle: const TextStyle(color: Colors.grey, fontSize: 14),
            prefixIcon: Icon(icon, size: 20, color: AppTheme.iconColor),
            suffixIcon: isReadOnly
                ? const Icon(Icons.lock_outline, size: 16, color: Colors.grey)
                : null,
            fillColor: isReadOnly ? const Color(0xFFF7FAFC) : Colors.white,
            filled: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppTheme.borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppTheme.borderColor),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTimePickerField(
    String label,
    TextEditingController controller,
    IconData icon, {
    bool isRequired = false,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
              if (isRequired)
                const TextSpan(
                  text: ' *',
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          readOnly: true,
          validator: validator,
          onTap: () async {
            final picked = await showTimePicker(
              context: context,
              initialTime: TimeOfDay.now(),
            );
            if (picked != null) {
              controller.text = picked.format(context);
            }
          },
          decoration: InputDecoration(
            prefixIcon: Icon(icon, size: 20, color: AppTheme.iconColor),
            hintText: 'Tap to pick time',
            hintStyle: const TextStyle(color: Colors.grey, fontSize: 14),
            fillColor: Colors.white,
            filled: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppTheme.borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppTheme.borderColor),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDatePickerField(
    String label,
    TextEditingController controller,
    IconData icon,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          readOnly: true,
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: DateTime.now(),
              firstDate: DateTime.now(),
              lastDate: DateTime.now().add(const Duration(days: 365)),
            );
            if (picked != null) {
              final formatted =
                  '${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}';
              if (controller.text.isEmpty) {
                controller.text = formatted;
              } else {
                controller.text = '${controller.text}, $formatted';
              }
            }
          },
          decoration: InputDecoration(
            prefixIcon: Icon(icon, size: 20, color: AppTheme.iconColor),
            hintText: 'Tap to pick date(s)',
            hintStyle: const TextStyle(color: Colors.grey, fontSize: 14),
            fillColor: Colors.white,
            filled: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppTheme.borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppTheme.borderColor),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDashboardView(bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Fixed Top Bar
        Container(
          padding: EdgeInsets.fromLTRB(
            isMobile ? 16 : 24,
            isMobile ? 8 : 20,
            isMobile ? 16 : 24,
            isMobile ? 6 : 10,
          ),
          color: Colors.transparent,
          child: _buildBannerTopBar(isMobile),
        ),
        // Scrollable Content
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 16.0 : 24.0,
              vertical: isMobile ? 12.0 : 16.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildGreeting(isMobile),
                SizedBox(height: isMobile ? 16 : 24),
                _buildStatsRow(isMobile),
                SizedBox(height: isMobile ? 16 : 24),
                _buildPatientsTable(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSidebar(bool isMobile) {
    final user = Provider.of<AuthProvider>(context).user;
    final isAnaesthetist = user?.role == 'Anaesthetist';
    final isDoctor = user?.role == 'Doctor' || isAnaesthetist;
    final isDark = AppTheme.isDark(context);

    return ValueListenableBuilder<bool>(
      valueListenable: SidebarState.isCollapsed,
      builder: (context, isSidebarCollapsed, _) {
        final effectiveCollapsed = isMobile ? false : isSidebarCollapsed;
        final width = isMobile
            ? double.infinity
            : (effectiveCollapsed ? 76.0 : 275.0);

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
            borderRadius: isMobile
                ? BorderRadius.zero
                : BorderRadius.circular(20),
            border: isMobile
                ? null
                : Border.all(color: AppTheme.getBorderColor(context)),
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
                    effectiveCollapsed ||
                    (!isMobile && sidebarBox.maxWidth < 210);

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
                            color: AppTheme.getBorderColor(
                              context,
                            ).withOpacity(0.6),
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

                    // Navigation Items (Scrollable Area driven by DoctorNavConfig)
                    Expanded(
                      child: ListView(
                        physics: const ClampingScrollPhysics(),
                        padding: EdgeInsets.symmetric(
                          horizontal: showCollapsed ? 4 : 0,
                          vertical: 10,
                        ),
                        children: DoctorNavConfig.getVisibleNavItems(user)
                            .map(
                              (item) => _buildSidebarItem(
                                item.index,
                                item.icon,
                                item.label,
                                isMobile: isMobile,
                                isCollapsed: showCollapsed,
                              ),
                            )
                            .toList(),
                      ),
                    ),

                    // Expand button when collapsed on desktop
                    if (showCollapsed && !isMobile)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(
                              color: AppTheme.getBorderColor(
                                context,
                              ).withOpacity(0.6),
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
                                if (user == null)
                                  return const SizedBox.shrink();

                                if (showCollapsed) {
                                  return Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Tooltip(
                                        message:
                                            '${user.rawFullname ?? user.fullname} (${context.translateRole(user.role)})',
                                        preferBelow: false,
                                        child: InkWell(
                                          onTap: () => UserProfileDialog.show(
                                            context,
                                            user,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            18,
                                          ),
                                          child: CircleAvatar(
                                            backgroundColor:
                                                AppTheme.primaryColor,
                                            radius: 18,
                                            child: Text(
                                              (user.rawFullname ??
                                                          user.fullname)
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
                                            color:
                                                AppTheme.getTextSecondaryColor(
                                                  context,
                                                ),
                                          ),
                                          visualDensity: VisualDensity.compact,
                                          constraints: const BoxConstraints(
                                            minWidth: 32,
                                            minHeight: 32,
                                          ),
                                          padding: EdgeInsets.zero,
                                          onPressed: () async {
                                            if (_activeAppointment != null) {
                                              final canLeave =
                                                  await _confirmLeaveConsultation();
                                              if (!canLeave) return;
                                            }
                                            LogoutHelper.showLogoutConfirmation(
                                              context,
                                              auth,
                                            );
                                          },
                                        ),
                                      ),
                                    ],
                                  );
                                }

                                return Row(
                                  children: [
                                    Expanded(
                                      child: InkWell(
                                        onTap: () => UserProfileDialog.show(
                                          context,
                                          user,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Row(
                                          children: [
                                            CircleAvatar(
                                              backgroundColor:
                                                  AppTheme.primaryColor,
                                              radius: 18,
                                              child: Text(
                                                (user.rawFullname ??
                                                            user.fullname)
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
                                                    user.rawFullname ??
                                                        user.fullname,
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontSize: 13,
                                                      color:
                                                          AppTheme.getTextPrimaryColor(
                                                            context,
                                                          ),
                                                    ),
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                  Text(
                                                    context.translateRole(
                                                      user.role,
                                                    ),
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color:
                                                          AppTheme.getTextSecondaryColor(
                                                            context,
                                                          ),
                                                      fontWeight:
                                                          FontWeight.w600,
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
                                        color: AppTheme.getTextSecondaryColor(
                                          context,
                                        ),
                                      ),
                                      onPressed: () async {
                                        if (_activeAppointment != null) {
                                          final canLeave =
                                              await _confirmLeaveConsultation();
                                          if (!canLeave) return;
                                        }
                                        LogoutHelper.showLogoutConfirmation(
                                          context,
                                          auth,
                                        );
                                      },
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

  Future<bool> _confirmLeaveConsultation() async {
    if (_activeAppointment == null) return true;
    final int? choice = await showDialog<int>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 28),
            SizedBox(width: 10),
            Text(
              'Exit Consultation?',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ],
        ),
        content: const Text(
          'You have an active consultation in progress. If you leave now, any unsaved consultation details will not be saved. Are you sure you want to exit without saving?',
          style: TextStyle(fontSize: 14),
        ),
        actionsPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        actions: [
          OutlinedButton(
            onPressed: () {
              ModalHistoryHelper.skipNextHistoryBack();
              Navigator.of(ctx).pop(0); // Cancel / Stay
            },
            style: AppTheme.outlinedButton,
            child: const Text('Stay on Consultation'),
          ),
          ElevatedButton(
            onPressed: () {
              ModalHistoryHelper.skipNextHistoryBack();
              Navigator.of(ctx).pop(1); // Leave / Exit
            },
            style: AppTheme.dangerButton,
            child: const Text('Exit Without Saving'),
          ),
        ],
      ),
    );

    if (choice == 1) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('consultation_draft_${_activeAppointment!.id}');
      } catch (_) {}
      UnsavedChangesHelper.clear();
      if (mounted) {
        AppRouter.clearLastKnownDoctorAppointment();
        setState(() {
          _activeAppointment = null;
        });
      }
      return true;
    }
    return false;
  }

  String _translateDoctorLabel(String label) {
    final lower = label.toLowerCase();
    if (lower == 'dashboard') return context.tr('dashboard', fallback: label);
    if (lower == 'patients' || lower.contains('patient'))
      return context.tr('patients', fallback: label);
    if (lower == 'profile' || lower.contains('profile'))
      return context.tr('profile', fallback: label);
    if (lower.contains('ipd'))
      return context.tr('ipd_management', fallback: label);
    if (lower.contains('speech') || lower.contains('dictation'))
      return 'Speech-to-Text (OT)';
    if (lower.contains('ot'))
      return context.tr('ot_management', fallback: label);
    if (lower.contains('lab')) return context.tr('laboratory', fallback: label);
    if (lower.contains('home visit') || lower.contains('home care'))
      return context.tr('home_visit_care', fallback: label);
    return label;
  }

  Widget _buildSidebarItem(
    int index,
    IconData icon,
    String label, {
    bool isMobile = false,
    bool isCollapsed = false,
  }) {
    final displayLabel = _translateDoctorLabel(label);
    bool isSelected = _selectedIndex == index;
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    final hasTimings =
        user?.role != 'Doctor' ||
        (user?.doctorProfile?.slotStartTime != null &&
            user!.doctorProfile!.slotStartTime!.isNotEmpty &&
            user.doctorProfile?.slotEndTime != null &&
            user.doctorProfile!.slotEndTime!.isNotEmpty &&
            user.doctorProfile?.slotDuration != null &&
            user.doctorProfile!.slotDuration!.isNotEmpty &&
            user.doctorProfile?.availableDays != null &&
            user.doctorProfile!.availableDays!.isNotEmpty);

    return InkWell(
      onTap: () async {
        if (isMobile) {
          Navigator.of(context).pop();
        }
        if (!hasTimings) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Please complete the basic details and profile details.',
              ),
              backgroundColor: Colors.red,
            ),
          );
          return;
        }

        if (_activeAppointment != null) {
          final canLeave = await _confirmLeaveConsultation();
          if (!canLeave) return;
        }

        _isEditingProfile = false;
        if (index == 0) {
          context.go(AppRoutes.doctorDashboard);
        } else if (index == 1) {
          context.go(AppRoutes.doctorPatients);
        } else if (index == 2) {
          context.go(AppRoutes.doctorProfile);
        } else if (index == 3) {
          context.go(AppRoutes.doctorIpd);
        } else if (index == 4) {
          context.go(AppRoutes.doctorOt);
        } else if (index == 5) {
          context.go(AppRoutes.doctorOt);
        } else if (index == 6) {
          context.go(AppRoutes.doctorLabReports);
        } else if (index == 7) {
          context.go(AppRoutes.doctorPatientRegistry);
        } else if (index == 8) {
          context.go(AppRoutes.doctorAppointments);
        } else if (index == 9) {
          context.go(AppRoutes.doctorAttendance);
        } else if (index == 10) {
          context.go(AppRoutes.doctorConsultationQueue);
        } else if (index == 11) {
          context.go(AppRoutes.doctorInsurance);
        } else {
          context.go(AppRoutes.doctorDashboard);
        }
      },
      borderRadius: BorderRadius.circular(10),
      child: Tooltip(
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
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: EdgeInsets.symmetric(
            horizontal: isCollapsed ? 8 : 12,
            vertical: isCollapsed ? 3 : 2,
          ),
          padding: EdgeInsets.symmetric(
            horizontal: isCollapsed ? 0 : 14,
            vertical: isCollapsed ? 10 : 11,
          ),
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: isCollapsed
              ? Center(
                  child: Icon(
                    icon,
                    color: isSelected
                        ? Colors.white
                        : AppTheme.getTextSecondaryColor(context),
                    size: 20,
                  ),
                )
              : Row(
                  children: [
                    Icon(
                      icon,
                      color: isSelected
                          ? Colors.white
                          : AppTheme.getTextSecondaryColor(context),
                      size: 20,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        displayLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : AppTheme.getTextPrimaryColor(context),
                          fontSize: 15,
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildBannerTopBar(bool isMobile) {
    final isDark = AppTheme.isDark(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final bool isCompact = width < 520;

        return Row(
          children: [
            if (isMobile)
              Builder(
                builder: (context) => IconButton(
                  icon: Icon(
                    Icons.menu,
                    color: AppTheme.getTextPrimaryColor(context),
                  ),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              ),

            // Responsive Quick Search
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: InkWell(
                  onTap: _showSearchOverlay,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    height: 40,
                    constraints: const BoxConstraints(maxWidth: 380),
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
                              fallback: isCompact
                                  ? 'Search...'
                                  : 'Quick search (e.g. Patient ID, Name)...',
                            ),
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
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

            const SizedBox(width: 8),

            // Notification Bell (rendered when space allows)
            if (width >= 320)
              Builder(
                builder: (context) {
                  final unreadCount = _notifications
                      .where((n) => n['is_read'] == false)
                      .length;
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      IconButton(
                        icon: Icon(
                          unreadCount > 0
                              ? Icons.notifications_active_outlined
                              : Icons.notifications_none_outlined,
                          color: unreadCount > 0
                              ? AppTheme.logoRed
                              : AppTheme.textSecondaryColor,
                        ),
                        onPressed: _showNotificationsOverlay,
                        tooltip: 'Notifications',
                      ),
                      if (unreadCount > 0)
                        Positioned(
                          right: 4,
                          top: 4,
                          child: IgnorePointer(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.dangerColor,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 18,
                                minHeight: 18,
                              ),
                              child: Center(
                                child: Text(
                                  unreadCount > 99 ? '99+' : '$unreadCount',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    height: 1.0,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),

            if (!isCompact) const SizedBox(width: 12),
            AppTopBarActions(
              showClock: !isCompact,
              liveClockWidget: const LiveClock(),
              showSettings: false,
              showLanguageToggle: false,
            ),
          ],
        );
      },
    );
  }

  Widget _buildHeader(bool isMobile, String name) {
    return Container(
      decoration: const BoxDecoration(color: Colors.transparent),
      padding: EdgeInsets.only(
        left: isMobile ? 16 : 24,
        right: isMobile ? 16 : 24,
        top: isMobile ? 8 : 20,
        bottom: isMobile ? 4 : 0,
      ),
      child: _buildBannerTopBar(isMobile),
    );
  }

  Widget _buildGreeting([bool isMobile = false]) {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    // Determine greeting based on time of day
    final hour = DateTime.now().hour;
    String greeting = 'Good Morning';
    if (hour >= 12 && hour < 17) greeting = 'Good Afternoon';
    if (hour >= 17) greeting = 'Good Evening';

    return Text(
      '$greeting, ${user?.rawFullname ?? 'Doctor'}',
      style: TextStyle(
        fontSize: isMobile ? 20 : 26,
        fontWeight: FontWeight.bold,
        color: const Color(0xFF1A202C),
      ),
    );
  }

  Widget _buildStatsRow(bool isMobile) {
    // Calculate real stats (deduplicated, separating IPD Admission Requests)
    final now = DateTime.now();
    final user = Provider.of<AuthProvider>(context, listen: false).user;

    final seenApptIds = <int>{};
    final uniqueDoctorAppts = <AppointmentModel>[];
    for (final a in _doctorAppointments) {
      if (a.id != null && !seenApptIds.add(a.id!)) continue;
      uniqueDoctorAppts.add(a);
    }

    bool isIpdAdmissionRequest(AppointmentModel a) {
      final s = a.status.trim().toLowerCase();
      return s == 'admission requested' || s == 'admitted';
    }

    final Map<int, String> apptStatusById = {
      for (final a in uniqueDoctorAppts)
        if (a.id != null) a.id!: a.status.trim().toLowerCase(),
    };

    final int todayCount = uniqueDoctorAppts
        .where(
          (a) =>
              _isSameDay(a.appointmentDate, now) &&
              !isIpdAdmissionRequest(a) &&
              a.status.trim().toLowerCase() != 'cancelled',
        )
        .length;
    final int confirmedCount = uniqueDoctorAppts.where((a) {
      final s = a.status.trim().toLowerCase();
      return s == 'confirmed' ||
          s == 'scheduled' ||
          s == 'waiting' ||
          s == 'booked' ||
          s == 'pending' ||
          s == 'checked in' ||
          s == 'checked-in' ||
          s == 'arrived' ||
          s == 'in consultation';
    }).length;
    final int totalAppointments = uniqueDoctorAppts
        .where(
          (a) =>
              !isIpdAdmissionRequest(a) &&
              a.status.trim().toLowerCase() != 'cancelled',
        )
        .length;

    final seenConsulIds = <dynamic>{};
    final int completedCount = _consultations.where((c) {
      if (!_isDoctorNameMatch(c['doctor_name'], user)) return false;
      final cid = c['id'];
      if (cid != null && !seenConsulIds.add(cid)) return false;

      // Exclude IPD admission requests from completed OPD consultation count
      final notes = (c['notes'] ?? '').toString().toUpperCase();
      if (notes.contains('[RECOMMENDED FOR ADMISSION]')) return false;
      final apptId = c['appointment_id'];
      if (apptId is int) {
        final linkedStatus = apptStatusById[apptId];
        if (linkedStatus == 'admission requested' ||
            linkedStatus == 'admitted') {
          return false;
        }
      }
      return true;
    }).length;

    final int ipdRequestCount = uniqueDoctorAppts
        .where((a) => isIpdAdmissionRequest(a))
        .length;

    final statItems = [
      _buildStatCard(
        'Total Appointments',
        totalAppointments.toString(),
        'All time',
        Icons.calendar_today_outlined,
        Colors.blue,
        isMobile,
      ),
      _buildStatCard(
        'Today\'s Appointments',
        todayCount.toString(),
        'Scheduled today',
        Icons.calendar_month_outlined,
        Colors.indigo,
        isMobile,
      ),
      _buildStatCard(
        'Confirmed Cases',
        confirmedCount.toString(),
        'Ready / In queue',
        Icons.check_circle_outline,
        Colors.green,
        isMobile,
      ),
      _buildStatCard(
        'Completed Cases',
        completedCount.toString(),
        'Consultations done',
        Icons.task_alt_outlined,
        Colors.teal,
        isMobile,
      ),
      _buildStatCard(
        'IPD Requests',
        ipdRequestCount.toString(),
        'Admission requests',
        Icons.hotel_outlined,
        Colors.deepOrange,
        isMobile,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 650) {
          // Compact 2-column grid on mobile so all 5 cards (including IPD Requests) are visible

          final double cardWidth = (constraints.maxWidth - 10) / 2;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (int i = 0; i < statItems.length; i++)
                SizedBox(
                  width: (statItems.length.isOdd && i == statItems.length - 1)
                      ? constraints.maxWidth
                      : cardWidth,
                  child: statItems[i],
                ),
            ],
          );
        }

        // Small cards in one row on desktop and tablet
        return Row(
          children: [
            for (int i = 0; i < statItems.length; i++) ...[
              Expanded(child: statItems[i]),
              if (i < statItems.length - 1) const SizedBox(width: 10),
            ],
          ],
        );
      },
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    String sub,
    IconData icon,
    Color color,
    bool isMobile,
  ) {
    return StatCard(
      title: title,
      value: value,
      subLabel: sub,
      icon: icon,
      color: color,
      isMobile: isMobile,
    );
  }

  Widget _buildPatientsTable() {
    final bool isMobile = MediaQuery.of(context).size.width < 800;
    List<AppointmentModel> filteredAppts = _doctorAppointments.where((a) {
      final status = a.status.toLowerCase().trim();
      // Exclude IPD Admission Requests from the appointments table
      if (status == 'admission requested' || status == 'admitted') {
        return false;
      }
      // If a specific date is selected, show all appointment statuses.
      // If we are viewing all dates, only display active statuses.
      if (_selectedDate == null) {
        if (status != 'confirmed' &&
            status != 'waiting' &&
            status != 'in consultation' &&
            status != 'checked in' &&
            status != 'checked-in' &&
            status != 'scheduled' &&
            status != 'booked' &&
            status != 'pending' &&
            status != 'arrived') {
          return false;
        }
      }
      if (_selectedDate != null &&
          !_isSameDay(a.appointmentDate, _selectedDate!)) {
        return false;
      }

      // Search logic
      if (_appointmentsSearchQuery.isNotEmpty) {
        final q = _appointmentsSearchQuery.toLowerCase();
        final matchName = a.patientName.toLowerCase().contains(q);
        final matchPhone = a.patientPhone?.toLowerCase().contains(q) ?? false;
        final matchDisplayId =
            a.patientDisplayId?.toLowerCase().contains(q) ?? false;
        final matchPatientId = a.patientId.toString().contains(q);
        if (!matchName && !matchPhone && !matchDisplayId && !matchPatientId) {
          return false;
        }
      }
      return true;
    }).toList();

    filteredAppts.sort((a, b) {
      if (a.appointmentTime.isEmpty && b.appointmentTime.isEmpty) return 0;
      if (a.appointmentTime.isEmpty) return 1;
      if (b.appointmentTime.isEmpty) return -1;
      try {
        final format = DateFormat('hh:mm a');
        final timeA = format.parse(a.appointmentTime);
        final timeB = format.parse(b.appointmentTime);
        return timeA.compareTo(timeB);
      } catch (e) {
        return a.appointmentTime.compareTo(b.appointmentTime);
      }
    });

    final int totalItems = filteredAppts.length;
    final int totalPages = (totalItems / _appointmentsItemsPerPage).ceil();
    if (_appointmentsCurrentPage >= totalPages && totalPages > 0) {
      _appointmentsCurrentPage = totalPages - 1;
    }

    final int startIndex = _appointmentsCurrentPage * _appointmentsItemsPerPage;
    final int endIndex = (startIndex + _appointmentsItemsPerPage < totalItems)
        ? startIndex + _appointmentsItemsPerPage
        : totalItems;
    final paginatedAppts = filteredAppts.sublist(startIndex, endIndex);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor.withOpacity(0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Table Card Header
          Padding(
            padding: EdgeInsets.all(isMobile ? 16 : 24),
            child: isMobile
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Appointments',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 18,
                                  ),
                                ),
                                Text(
                                  _selectedDate != null
                                      ? DateFormat(
                                          'dd/MM/yyyy',
                                        ).format(_selectedDate!)
                                      : 'All Records',
                                  style: const TextStyle(
                                    color: AppTheme.textSecondaryColor,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppTheme.borderColor),
                            ),
                            child: IconButton(
                              icon: const Icon(
                                Icons.refresh,
                                size: 19,
                                color: AppTheme.primaryColor,
                              ),
                              padding: EdgeInsets.zero,
                              onPressed: _fetchDoctorData,
                              tooltip: 'Refresh',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFFCBD5E1),
                            width: 1.0,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.search,
                              size: 16,
                              color: AppTheme.textSecondaryColor,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _appointmentsSearchCtrl,
                                onChanged: (val) {
                                  setState(() {
                                    _appointmentsCurrentPage = 0;
                                  });
                                },
                                decoration: const InputDecoration(
                                  hintText: 'Search patients...',
                                  hintStyle: TextStyle(
                                    fontSize: 12.5,
                                    color: AppTheme.textSecondaryColor,
                                  ),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  errorBorder: InputBorder.none,
                                  focusedErrorBorder: InputBorder.none,
                                  disabledBorder: InputBorder.none,
                                  filled: false,
                                  fillColor: Colors.transparent,
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                ),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            if (_appointmentsSearchCtrl.text.isNotEmpty)
                              InkWell(
                                onTap: () {
                                  _appointmentsSearchCtrl.clear();
                                  setState(() {
                                    _appointmentsSearchQuery = '';
                                    _appointmentsCurrentPage = 0;
                                  });
                                },
                                child: const Icon(
                                  Icons.close,
                                  size: 15,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _selectedDate ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2101),
                            selectableDayPredicate: (DateTime date) {
                              final dateStr = DateFormat(
                                'dd/MM/yyyy',
                              ).format(date);
                              final isBooked = _doctorAppointments.any(
                                (a) => a.appointmentDate == dateStr,
                              );
                              final isToday =
                                  date.day == DateTime.now().day &&
                                  date.month == DateTime.now().month &&
                                  date.year == DateTime.now().year;
                              final isCurrentSelection =
                                  _selectedDate != null &&
                                  date.day == _selectedDate!.day &&
                                  date.month == _selectedDate!.month &&
                                  date.year == _selectedDate!.year;
                              return isBooked || isToday || isCurrentSelection;
                            },
                            builder: (context, child) {
                              return Theme(
                                data: Theme.of(context).copyWith(
                                  colorScheme: const ColorScheme.light(
                                    primary: AppTheme.primaryColor,
                                  ),
                                ),
                                child: child!,
                              );
                            },
                          );
                          if (picked != null) {
                            setState(() => _selectedDate = picked);
                          }
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          height: 40,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: AppTheme.backgroundColor,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.borderColor),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.calendar_today,
                                size: 15,
                                color: AppTheme.primaryColor,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _selectedDate == null
                                      ? 'Filter by Date'
                                      : DateFormat(
                                          'dd/MM/yyyy',
                                        ).format(_selectedDate!),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              if (_selectedDate != null)
                                InkWell(
                                  onTap: () =>
                                      setState(() => _selectedDate = null),
                                  child: const Padding(
                                    padding: EdgeInsets.all(4),
                                    child: Icon(
                                      Icons.close,
                                      size: 15,
                                      color: AppTheme.textSecondaryColor,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                : Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    runSpacing: 12,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Appointments',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                          if (_selectedDate != null)
                            Text(
                              DateFormat('dd/MM/yyyy').format(_selectedDate!),
                              style: const TextStyle(
                                color: AppTheme.textSecondaryColor,
                                fontSize: 12,
                              ),
                            )
                          else
                            const Text(
                              'All Records',
                              style: TextStyle(
                                color: AppTheme.textSecondaryColor,
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          // Search Bar
                          Container(
                            width: isMobile ? double.infinity : 250,
                            constraints: BoxConstraints(
                              maxWidth: isMobile ? double.infinity : 250,
                              minWidth: 160,
                            ),
                            height: 38,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFCBD5E1),
                                width: 1.0,
                              ),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.search,
                                  size: 16,
                                  color: AppTheme.textSecondaryColor,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: _appointmentsSearchCtrl,
                                    onChanged: (val) {
                                      setState(() {
                                        _appointmentsCurrentPage = 0;
                                      });
                                    },
                                    decoration: const InputDecoration(
                                      hintText: 'Search patients...',
                                      hintStyle: TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textSecondaryColor,
                                      ),
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      errorBorder: InputBorder.none,
                                      focusedErrorBorder: InputBorder.none,
                                      disabledBorder: InputBorder.none,
                                      filled: false,
                                      fillColor: Colors.transparent,
                                      isDense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                                if (_appointmentsSearchCtrl.text.isNotEmpty)
                                  InkWell(
                                    onTap: () {
                                      _appointmentsSearchCtrl.clear();
                                      setState(() {
                                        _appointmentsSearchQuery = '';
                                        _appointmentsCurrentPage = 0;
                                      });
                                    },
                                    child: const Icon(
                                      Icons.close,
                                      size: 14,
                                      color: AppTheme.textSecondaryColor,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          // Date Filter Button
                          InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _selectedDate ?? DateTime.now(),
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2101),
                                selectableDayPredicate: (DateTime date) {
                                  final dateStr = DateFormat(
                                    'dd/MM/yyyy',
                                  ).format(date);
                                  final isBooked = _doctorAppointments.any(
                                    (a) => a.appointmentDate == dateStr,
                                  );

                                  final isToday =
                                      date.day == DateTime.now().day &&
                                      date.month == DateTime.now().month &&
                                      date.year == DateTime.now().year;
                                  final isCurrentSelection =
                                      _selectedDate != null &&
                                      date.day == _selectedDate!.day &&
                                      date.month == _selectedDate!.month &&
                                      date.year == _selectedDate!.year;

                                  return isBooked ||
                                      isToday ||
                                      isCurrentSelection;
                                },
                                builder: (context, child) {
                                  return Theme(
                                    data: Theme.of(context).copyWith(
                                      colorScheme: const ColorScheme.light(
                                        primary: AppTheme.primaryColor,
                                      ),
                                    ),
                                    child: child!,
                                  );
                                },
                              );
                              if (picked != null) {
                                setState(() => _selectedDate = picked);
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.backgroundColor,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppTheme.borderColor),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.calendar_today,
                                    size: 14,
                                    color: AppTheme.primaryColor,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _selectedDate == null
                                        ? 'Filter Date'
                                        : DateFormat(
                                            'dd/MM/yyyy',
                                          ).format(_selectedDate!),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  if (_selectedDate != null) ...[
                                    const SizedBox(width: 8),
                                    InkWell(
                                      onTap: () =>
                                          setState(() => _selectedDate = null),
                                      child: const Icon(
                                        Icons.close,
                                        size: 14,
                                        color: AppTheme.textSecondaryColor,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.refresh,
                              color: AppTheme.primaryColor,
                            ),
                            onPressed: _fetchDoctorData,
                            tooltip: 'Refresh',
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
          if (isMobile) ...[
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(32.0),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (filteredAppts.isEmpty)
              Padding(
                padding: const EdgeInsets.all(32.0),
                child: Center(
                  child: Column(
                    children: [
                      Icon(
                        Icons.event_busy,
                        size: 44,
                        color: Colors.grey.withOpacity(0.35),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _selectedDate == null
                            ? 'No records found'
                            : 'No appointments for this date',
                        style: const TextStyle(
                          color: AppTheme.textSecondaryColor,
                          fontSize: 13.5,
                        ),
                      ),
                      if (_selectedDate != null) ...[
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () => setState(() => _selectedDate = null),
                          icon: const Icon(Icons.list_alt, size: 16),
                          label: Text(
                            _doctorAppointments.isNotEmpty
                                ? 'View All Appointments (${_doctorAppointments.length})'
                                : 'View All Records',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: paginatedAppts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) =>
                      _buildMobileAppointmentCard(paginatedAppts[index]),
                ),
              ),
            if (totalPages > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.showingEntries(
                        start: startIndex + 1,
                        end: endIndex,
                        total: totalItems,
                      ),
                      style: const TextStyle(
                        color: AppTheme.textSecondaryColor,
                        fontSize: 12,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left),
                          padding: const EdgeInsets.all(4),
                          constraints: const BoxConstraints(),
                          splashRadius: 20,
                          onPressed: _appointmentsCurrentPage > 0
                              ? () => setState(() => _appointmentsCurrentPage--)
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          context.pageOfTotal(
                            _appointmentsCurrentPage + 1,
                            totalPages,
                          ),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 12),
                        IconButton(
                          icon: const Icon(Icons.chevron_right),
                          padding: const EdgeInsets.all(4),
                          constraints: const BoxConstraints(),
                          splashRadius: 20,
                          onPressed: _appointmentsCurrentPage < totalPages - 1
                              ? () => setState(() => _appointmentsCurrentPage++)
                              : null,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ] else
            LayoutBuilder(
              builder: (context, constraints) {
                final tableWidth = math.max(960.0, constraints.maxWidth);
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: tableWidth,
                    child: Column(
                      children: [
                        // Table Rows Header
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 14,
                          ),
                          decoration: AppTheme.tableHeaderDecoration(context),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: _buildTableHeaderText(
                                  'TIME',
                                  icon: Icons.access_time,
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: _buildTableHeaderText(
                                  'DATE',
                                  icon: Icons.calendar_today_outlined,
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: _buildTableHeaderText(
                                  'PATIENT',
                                  icon: Icons.person_outline,
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: _buildTableHeaderText(
                                  'TYPE',
                                  icon: Icons.category_outlined,
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: _buildTableHeaderText(
                                  'REASON',
                                  icon: Icons.info_outline,
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: _buildTableHeaderText(
                                  'STATUS',
                                  icon: Icons.verified_outlined,
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Align(
                                  alignment: Alignment.center,
                                  child: _buildTableHeaderText(
                                    'ACTION',
                                    icon: Icons.bolt_outlined,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        if (_isLoading)
                          const Padding(
                            padding: EdgeInsets.all(32.0),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (filteredAppts.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(48.0),
                            child: Center(
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.event_busy,
                                    size: 48,
                                    color: Colors.grey.withOpacity(0.3),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    _selectedDate == null
                                        ? 'No records found'
                                        : 'No appointments for this date',
                                    style: const TextStyle(
                                      color: AppTheme.textSecondaryColor,
                                      fontSize: 14,
                                    ),
                                  ),
                                  if (_selectedDate != null)
                                    ElevatedButton.icon(
                                      onPressed: () =>
                                          setState(() => _selectedDate = null),
                                      icon: const Icon(
                                        Icons.list_alt,
                                        size: 16,
                                      ),
                                      label: Text(
                                        _doctorAppointments.isNotEmpty
                                            ? 'View All Appointments (${_doctorAppointments.length})'
                                            : 'View All Records',
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppTheme.primaryColor,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 8,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          )
                        else
                          ...paginatedAppts.map((appt) {
                            return Column(
                              children: [
                                _buildPatientTableRow(appt),
                                const Divider(height: 1),
                              ],
                            );
                          }).toList(),

                        if (totalPages > 1)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 16,
                            ),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final bool useStacked =
                                    constraints.maxWidth < 520;
                                if (useStacked) {
                                  return Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        context.showingEntries(
                                          start: startIndex + 1,
                                          end: endIndex,
                                          total: totalItems,
                                        ),
                                        style: const TextStyle(
                                          color: AppTheme.textSecondaryColor,
                                          fontSize: 12,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          IconButton(
                                            icon: const Icon(
                                              Icons.chevron_left,
                                            ),
                                            padding: const EdgeInsets.all(4),
                                            constraints: const BoxConstraints(),
                                            splashRadius: 20,
                                            onPressed:
                                                _appointmentsCurrentPage > 0
                                                ? () => setState(
                                                    () =>
                                                        _appointmentsCurrentPage--,
                                                  )
                                                : null,
                                          ),
                                          const SizedBox(width: 12),
                                          Text(
                                            context.pageOfTotal(
                                              _appointmentsCurrentPage + 1,
                                              totalPages,
                                            ),
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          IconButton(
                                            icon: const Icon(
                                              Icons.chevron_right,
                                            ),
                                            padding: const EdgeInsets.all(4),
                                            constraints: const BoxConstraints(),
                                            splashRadius: 20,
                                            onPressed:
                                                _appointmentsCurrentPage <
                                                    totalPages - 1
                                                ? () => setState(
                                                    () =>
                                                        _appointmentsCurrentPage++,
                                                  )
                                                : null,
                                          ),
                                        ],
                                      ),
                                    ],
                                  );
                                }
                                return Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        context.showingEntries(
                                          start: startIndex + 1,
                                          end: endIndex,
                                          total: totalItems,
                                        ),
                                        style: const TextStyle(
                                          color: AppTheme.textSecondaryColor,
                                          fontSize: 13,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.chevron_left),
                                          padding: const EdgeInsets.all(4),
                                          constraints: const BoxConstraints(),
                                          splashRadius: 20,
                                          onPressed:
                                              _appointmentsCurrentPage > 0
                                              ? () => setState(
                                                  () =>
                                                      _appointmentsCurrentPage--,
                                                )
                                              : null,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          context.pageOfTotal(
                                            _appointmentsCurrentPage + 1,
                                            totalPages,
                                          ),
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        IconButton(
                                          icon: const Icon(Icons.chevron_right),
                                          padding: const EdgeInsets.all(4),
                                          constraints: const BoxConstraints(),
                                          splashRadius: 20,
                                          onPressed:
                                              _appointmentsCurrentPage <
                                                  totalPages - 1
                                              ? () => setState(
                                                  () =>
                                                      _appointmentsCurrentPage++,
                                                )
                                              : null,
                                        ),
                                      ],
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildTableHeaderText(
    String title, {
    IconData? icon,
    TextAlign textAlign = TextAlign.start,
  }) {
    final textWidget = Text(
      title,
      textAlign: textAlign,
      style: AppTheme.tableHeadingTextStyle(context, textAlign: textAlign),
      overflow: TextOverflow.ellipsis,
    );
    if (icon != null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: textAlign == TextAlign.center
            ? MainAxisAlignment.center
            : MainAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: AppTheme.tableHeadingIconSize,
            color: AppTheme.getTableHeadingIconColor(context),
          ),
          const SizedBox(width: 6),
          Flexible(child: textWidget),
        ],
      );
    }
    return textWidget;
  }

  Color _appointmentStatusColor(String status) {
    switch (status) {
      case 'Confirmed':
        return AppTheme.successColor;
      case 'Waiting':
        return Colors.orange;
      case 'Completed':
      case 'Cancelled':
        return Colors.red;
      case 'Checked In':
        return Colors.blue;
      default:
        return AppTheme.primaryColor;
    }
  }

  Widget _buildAppointmentActionButton(
    AppointmentModel appt, {
    bool fullWidth = false,
  }) {
    Widget wrap(Widget btn) => fullWidth
        ? SizedBox(width: double.infinity, height: 40, child: btn)
        : btn;

    if (appt.status == 'Waiting' ||
        appt.status == 'Confirmed' ||
        appt.status == 'Checked In' ||
        appt.status == 'Checked-in' ||
        appt.status == 'Admitted' ||
        appt.status == 'Scheduled' ||
        appt.status == 'Booked' ||
        appt.status == 'Pending' ||
        appt.status == 'Arrived') {
      return wrap(
        ElevatedButton.icon(
          onPressed: () => _startConsultation(appt),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.primaryColor,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          icon: const Icon(Icons.medical_services_outlined, size: 16),
          label: const Text(
            'Take Consultation',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ),
      );
    }
    if (appt.status == 'In Consultation') {
      return wrap(
        ElevatedButton.icon(
          onPressed: () => _resumeConsultation(appt),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.secondaryColor,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          icon: const Icon(Icons.play_circle_outline, size: 16),
          label: const Text(
            'Resume Consultation',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ),
      );
    }
    if (appt.status == 'Completed') {
      return wrap(
        OutlinedButton.icon(
          onPressed: () => _startSecondConsultation(appt),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppTheme.primaryColor,
            side: const BorderSide(color: AppTheme.primaryColor),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          icon: const Icon(Icons.add_circle_outline, size: 15),
          label: const Text(
            'Second Consult',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ),
      );
    }
    return fullWidth
        ? const SizedBox.shrink()
        : const Text(
            '-',
            style: TextStyle(
              color: AppTheme.textSecondaryColor,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          );
  }

  Widget _buildMobileAppointmentCard(AppointmentModel appt) {
    final Color statusColor = _appointmentStatusColor(appt.status);
    final String patientIdText = appt.patientDisplayId?.isNotEmpty == true
        ? appt.patientDisplayId!
        : appt.patientId.toString();
    final String reasonText = appt.reasonForVisit?.isNotEmpty == true
        ? appt.reasonForVisit!
        : 'N/A';
    final String rewardsInfo = appt.isRewardsConsultation
        ? 'Rewards: ${appt.rewardsCoinsRedeemed ?? 0} coins redeemed'
              '${appt.rewardsConsultationType == null ? '' : ' • ${appt.rewardsConsultationType}'}'
              '${appt.rewardsRedemptionStatus == null ? '' : ' • ${appt.rewardsRedemptionStatus}'}'
        : '';
    final String appointmentTypeLabel = appt.isRewardsConsultation
        ? 'Rewards Consultation – Free'
              '${appt.rewardsConsultationType == null ? '' : ' • ${appt.rewardsConsultationType}'}'
        : appt.appointmentType;
    final String dateLabel = _isSameDay(appt.appointmentDate, DateTime.now())
        ? 'Today'
        : appt.appointmentDate;
    final Widget actionBtn = _buildAppointmentActionButton(
      appt,
      fullWidth: true,
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: AppTheme.primaryColor.withOpacity(0.1),
                radius: 18,
                child: Text(
                  appt.patientName.isNotEmpty
                      ? appt.patientName[0].toUpperCase()
                      : 'P',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryColor,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            appt.patientName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14.5,
                              color: AppTheme.textPrimaryColor,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (appt.tokenNumber != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: AppTheme.primaryColor.withOpacity(0.25),
                              ),
                            ),
                            child: Text(
                              'T#${appt.tokenNumber}',
                              style: const TextStyle(
                                color: AppTheme.primaryColor,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      patientIdText,
                      style: const TextStyle(
                        color: AppTheme.textSecondaryColor,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  appt.status,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.access_time,
                      size: 13,
                      color: AppTheme.textSecondaryColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '$dateLabel • ${appt.appointmentTime}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimaryColor,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Text(
                        appointmentTypeLabel,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textSecondaryColor,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                if (appt.isRewardsConsultation) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Dr. ${appt.doctorName} • ${appt.department}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                  if (appt.patientPhone?.isNotEmpty == true)
                    Text(
                      'Patient phone: ${appt.patientPhone}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                ],
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 13,
                      color: AppTheme.textSecondaryColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Reason: $reasonText',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondaryColor,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                if (rewardsInfo.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    rewardsInfo,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Colors.green,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (actionBtn is! SizedBox || actionBtn.child != null) ...[
            const SizedBox(height: 10),
            actionBtn,
          ],
        ],
      ),
    );
  }

  Widget _buildPatientTableRow(AppointmentModel appt) {
    final Color statusColor = _appointmentStatusColor(appt.status);

    final patientIdText = appt.patientDisplayId?.isNotEmpty == true
        ? appt.patientDisplayId!
        : appt.patientId.toString();
    final reasonText = appt.reasonForVisit?.isNotEmpty == true
        ? appt.reasonForVisit!
        : 'N/A';
    final rewardsInfo = appt.isRewardsConsultation
        ? 'Rewards: ${appt.rewardsCoinsRedeemed ?? 0} coins redeemed'
              '${appt.rewardsConsultationType == null ? '' : ' • ${appt.rewardsConsultationType}'}'
              '${appt.rewardsRedemptionStatus == null ? '' : ' • ${appt.rewardsRedemptionStatus}'}'
        : '';

    return InkWell(
      onTap: () async {
        if (appt.status == 'Waiting' ||
            appt.status == 'Confirmed' ||
            appt.status == 'Checked In' ||
            appt.status == 'Checked-in' ||
            appt.status == 'Scheduled' ||
            appt.status == 'Booked' ||
            appt.status == 'Pending' ||
            appt.status == 'Arrived' ||
            appt.status == 'Admitted') {
          await _startConsultation(appt);
        } else if (appt.status == 'In Consultation') {
          _resumeConsultation(appt);
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Row(
          children: [
            // Time Column
            Expanded(
              flex: 2,
              child: Text(
                appt.appointmentTime,
                style: const TextStyle(
                  color: AppTheme.textSecondaryColor,
                  fontSize: 13,
                ),
              ),
            ),

            // Date Column
            Expanded(
              flex: 2,
              child: _isSameDay(appt.appointmentDate, DateTime.now())
                  ? const Text(
                      'Today',
                      style: TextStyle(
                        color: AppTheme.textSecondaryColor,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    )
                  : Text(
                      appt.appointmentDate,
                      style: const TextStyle(
                        color: AppTheme.textSecondaryColor,
                        fontSize: 13,
                      ),
                    ),
            ),

            // Patient Column
            Expanded(
              flex: 3,
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: AppTheme.primaryColor.withOpacity(0.1),
                    radius: 16,
                    child: Text(
                      appt.patientName.isNotEmpty
                          ? appt.patientName[0].toUpperCase()
                          : 'P',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      //                       mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                appt.patientName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (appt.tokenNumber != null) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: AppTheme.primaryColor.withOpacity(
                                      0.25,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  'T#${appt.tokenNumber}',
                                  style: const TextStyle(
                                    color: AppTheme.primaryColor,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          patientIdText,
                          style: const TextStyle(
                            color: AppTheme.textSecondaryColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (appt.isRewardsConsultation &&
                            appt.patientPhone?.isNotEmpty == true)
                          Text(
                            appt.patientPhone!,
                            style: const TextStyle(
                              color: AppTheme.textSecondaryColor,
                              fontSize: 10.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Type Column
            Expanded(
              flex: 2,
              child: Text(
                appt.isRewardsConsultation
                    ? 'Rewards Consultation – Free'
                          '${appt.rewardsConsultationType == null ? '' : '\n${appt.rewardsConsultationType}'}'
                    : appt.appointmentType,
                style: const TextStyle(
                  color: AppTheme.textSecondaryColor,
                  fontSize: 13,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),

            // Reason Column
            Expanded(
              flex: 3,
              child: Tooltip(
                message: [
                  reasonText,
                  rewardsInfo,
                ].where((text) => text.isNotEmpty).join('\n'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reasonText,
                      style: const TextStyle(
                        color: AppTheme.textSecondaryColor,
                        fontSize: 13,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (rewardsInfo.isNotEmpty)
                      Text(
                        rewardsInfo,
                        style: const TextStyle(
                          color: Colors.green,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
            ),

            // Status Column
            Expanded(
              flex: 2,
              child: UnconstrainedBox(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    appt.status,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),

            // Action Column (always same width)
            Expanded(
              flex: 3,
              child: Align(
                alignment: Alignment.center,
                child: _buildAppointmentActionButton(appt),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnaesthetistDashboardView(bool isMobile) {
    // Calculate stats
    final totalCases = _anaesthetistOtCases
        .where((c) => c.status != 'OT Case Closed')
        .length;
    final pacPending = _anaesthetistOtCases
        .where(
          (c) => c.status == 'OT Scheduled' || c.status == 'Pre-Op Completed',
        )
        .length;
    final activeRecovery = _anaesthetistOtCases
        .where((c) => c.status == 'Post-Op Monitoring')
        .length;
    final emergencyCases = _anaesthetistOtCases
        .where(
          (c) =>
              c.priority?.toLowerCase() == 'emergency' &&
              c.status != 'OT Case Closed',
        )
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Fixed Top Bar
        Container(
          padding: EdgeInsets.fromLTRB(
            isMobile ? 16 : 24,
            20,
            isMobile ? 16 : 24,
            10,
          ),
          color: Colors.transparent,
          child: _buildBannerTopBar(isMobile),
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
                _buildAnaesthetistGreeting(),
                const SizedBox(height: 24),
                _buildAnaesthetistStatsRow(
                  isMobile,
                  totalCases,
                  pacPending,
                  activeRecovery,
                  emergencyCases,
                ),
                const SizedBox(height: 24),
                _buildAnaesthetistScheduleTable(isMobile),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAnaesthetistGreeting([bool isMobile = false]) {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    final hour = DateTime.now().hour;
    String greeting = 'Good Morning';
    if (hour >= 12 && hour < 17) greeting = 'Good Afternoon';
    if (hour >= 17) greeting = 'Good Evening';

    return Text(
      '$greeting, Dr. ${user?.rawFullname ?? 'Anaesthetist'}',
      style: TextStyle(
        fontSize: isMobile ? 20 : 26,
        fontWeight: FontWeight.bold,
        color: const Color(0xFF1A202C),
      ),
    );
  }

  Widget _buildAnaesthetistStatsRow(
    bool isMobile,
    int totalCases,
    int pacPending,
    int activeRecovery,
    int emergencyCases,
  ) {
    final statCards = [
      _buildStatCard(
        'Active OT Cases',
        totalCases.toString(),
        'Current schedule',
        Icons.calendar_today_outlined,
        Colors.blue,
        isMobile,
      ),
      _buildStatCard(
        'PAC Clearance Pending',
        pacPending.toString(),
        'Needs clearance',
        Icons.assignment_turned_in_outlined,
        Colors.orange,
        isMobile,
      ),
      _buildStatCard(
        'Active Recovery (PACU)',
        activeRecovery.toString(),
        'Monitoring',
        Icons.monitor_heart_outlined,
        Colors.green,
        isMobile,
      ),
      _buildStatCard(
        'Emergency Surgeries',
        emergencyCases.toString(),
        'High priority',
        Icons.emergency_outlined,
        Colors.red,
        isMobile,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 650) {
          // Compact horizontally scrollable single row on mobile
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: statCards.asMap().entries.map((entry) {
                final isLast = entry.key == statCards.length - 1;
                return Padding(
                  padding: EdgeInsets.only(right: isLast ? 0 : 10),
                  child: SizedBox(width: 205, child: entry.value),
                );
              }).toList(),
            ),
          );
        }

        // Small cards in one row on desktop and tablet
        return Row(
          children: [
            Expanded(child: statCards[0]),
            const SizedBox(width: 12),
            Expanded(child: statCards[1]),
            const SizedBox(width: 12),
            Expanded(child: statCards[2]),
            const SizedBox(width: 12),
            Expanded(child: statCards[3]),
          ],
        );
      },
    );
  }

  Widget _buildAnaesthetistScheduleTable(bool isMobile) {
    // Show only open cases
    final activeCases = _anaesthetistOtCases
        .where((c) => c.status != 'OT Case Closed')
        .toList();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor.withOpacity(0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Anaesthesia Case Schedule',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Today\'s scheduled cases and pre-anesthesia clearance list',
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
          ),
          if (activeCases.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(40.0),
                child: Text(
                  'No active OT cases found for today.',
                  style: TextStyle(color: AppTheme.textSecondaryColor),
                ),
              ),
            )
          else if (isMobile)
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: activeCases.length,
              itemBuilder: (context, index) {
                final c = activeCases[index];
                return _buildAnaesthetistCaseCard(c);
              },
            )
          else
            _buildAnaesthetistDesktopTable(activeCases),
        ],
      ),
    );
  }

  Widget _buildAnaesthetistCaseCard(OtCase c) {
    final bool needsPac =
        c.status == 'OT Scheduled' || c.status == 'Pre-Op Completed';
    final bool inRecovery = c.status == 'Post-Op Monitoring';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                c.patientName,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
              _buildPriorityBadge(c.priority ?? 'Elective'),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${c.patientId} • ${c.gender} • ${c.age}y',
            style: const TextStyle(
              color: AppTheme.textSecondaryColor,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          _infoRow(Icons.healing_outlined, 'Surgery: ${c.surgeryType ?? '-'}'),
          _infoRow(Icons.meeting_room_outlined, 'OT Room: ${c.otRoom ?? '-'}'),
          _infoRow(Icons.access_time, 'Slot: ${c.surgerySlot ?? '-'}'),
          _infoRow(
            Icons.assignment_ind_outlined,
            'Surgeon: Dr. ${c.surgeon ?? '-'}',
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildStatusBadge(c.status),
              _buildCaseActionButton(c, needsPac, inRecovery, compact: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        children: [
          Icon(icon, size: 14, color: AppTheme.textSecondaryColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textPrimaryColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnaesthetistDesktopTable(List<OtCase> cases) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 28,
        horizontalMargin: 24,
        headingRowColor: WidgetStateProperty.resolveWith(
          (states) => AppTheme.getTableHeadingRowColor(context),
        ),
        headingTextStyle: AppTheme.tableHeadingTextStyle(context),
        columns: [
          AppTheme.dataColumnHeader(
            context: context,
            label: 'Patient ID & Name',
            icon: Icons.person_outline,
          ),
          AppTheme.dataColumnHeader(
            context: context,
            label: 'Surgery Type',
            icon: Icons.healing_outlined,
          ),
          AppTheme.dataColumnHeader(
            context: context,
            label: 'Room / Slot',
            icon: Icons.meeting_room_outlined,
          ),
          AppTheme.dataColumnHeader(
            context: context,
            label: 'Surgeon',
            icon: Icons.medical_services_outlined,
          ),
          AppTheme.dataColumnHeader(
            context: context,
            label: 'Priority',
            icon: Icons.priority_high_outlined,
          ),
          AppTheme.dataColumnHeader(
            context: context,
            label: 'Status',
            icon: Icons.verified_outlined,
          ),
          AppTheme.dataColumnHeader(
            context: context,
            label: 'Actions',
            icon: Icons.settings_outlined,
          ),
        ],
        rows: cases.map((c) {
          final bool needsPac =
              c.status == 'OT Scheduled' || c.status == 'Pre-Op Completed';
          final bool inRecovery = c.status == 'Post-Op Monitoring';
          return DataRow(
            cells: [
              DataCell(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      c.patientName,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      '${c.patientId} • ${c.gender} • ${c.age}y',
                      style: const TextStyle(
                        color: AppTheme.textSecondaryColor,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              DataCell(
                Text(
                  c.surgeryType ?? '-',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              DataCell(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      c.otRoom ?? 'Unscheduled',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    if (c.surgerySlot != null)
                      Text(
                        c.surgerySlot!,
                        style: const TextStyle(
                          color: AppTheme.textSecondaryColor,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
              DataCell(
                Text(
                  'Dr. ${c.surgeon ?? "-"}',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              DataCell(_buildPriorityBadge(c.priority ?? 'Elective')),
              DataCell(_buildStatusBadge(c.status)),
              DataCell(
                _buildCaseActionButton(c, needsPac, inRecovery, compact: false),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildPriorityBadge(String priority) {
    final isEmerg = priority.toLowerCase() == 'emergency';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isEmerg ? const Color(0xFFFFEBEE) : const Color(0xFFE3F2FD),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isEmerg ? const Color(0xFFFFCDD2) : const Color(0xFFBBDEFB),
        ),
      ),
      child: Text(
        priority,
        style: TextStyle(
          color: isEmerg ? const Color(0xFFC62828) : const Color(0xFF1565C0),
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color bg = const Color(0xFFF1F5F9);
    Color text = const Color(0xFF475569);
    Color border = const Color(0xFFE2E8F0);

    if (status == 'Pre-Op Completed') {
      bg = const Color(0xFFFFF7ED);
      text = const Color(0xFFC2410C);
      border = const Color(0xFFFFEDD5);
    } else if (status == 'Anaesthesia Cleared') {
      bg = const Color(0xFFECFDF5);
      text = const Color(0xFF047857);
      border = const Color(0xFFD1FAE5);
    } else if (status == 'Post-Op Monitoring') {
      bg = const Color(0xFFF0FDF4);
      text = const Color(0xFF15803D);
      border = const Color(0xFFDCFCE7);
    } else if (status == 'Surgery In Progress') {
      bg = const Color(0xFFF0F9FF);
      text = const Color(0xFF0369A1);
      border = const Color(0xFFE0F2FE);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: text,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildCaseActionButton(
    OtCase c,
    bool needsPac,
    bool inRecovery, {
    required bool compact,
  }) {
    String label = 'Open OT Step';
    IconData icon = Icons.chevron_right;
    Color color = AppTheme.primaryColor;
    int targetTab = 1; // Default to Active Cases list

    if (needsPac) {
      label = 'Anesthesia Assessment (PAC)';
      icon = Icons.assignment_turned_in_outlined;
      color = Colors.orange;
      targetTab = 1; // tab index or case details
    } else if (inRecovery) {
      label = 'Monitor PACU Recovery';
      icon = Icons.monitor_heart_outlined;
      color = Colors.green;
      targetTab = 1;
    }

    return ElevatedButton.icon(
      onPressed: () {
        setState(() {
          _otInitialSelectedCase = c;
          _otInitialTab = targetTab;
          _selectedIndex = 4; // OT Management Screen
        });
      },
      icon: Icon(icon, size: 14, color: Colors.white),
      label: Text(
        compact ? (needsPac ? 'PAC Assessment' : 'PACU Recovery') : label,
        style: const TextStyle(color: Colors.white, fontSize: 11),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        elevation: 0,
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
    );
  }

  Widget _buildLabReportsView(bool isMobile) {
    if (_isLoadingLabReports) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(40.0),
          child: CircularProgressIndicator(),
        ),
      );
    }

    // Grouping logic
    final Map<String, List<Map<String, dynamic>>> groups = {};
    for (final req in _labReports) {
      final String groupKey =
          req['consultation_id']?.toString() ?? 'single_${req['id']}';
      if (!groups.containsKey(groupKey)) {
        groups[groupKey] = [];
      }
      groups[groupKey]!.add(req);
    }

    final filteredGroups = <List<Map<String, dynamic>>>[];
    for (final entry in groups.entries) {
      final groupReqs = entry.value;

      final matchesSearch = groupReqs.any((req) {
        final patientName = (req['patient_name'] ?? '')
            .toString()
            .toLowerCase();
        final patientId =
            (req['patient_display_id'] ?? req['patient_id']?.toString() ?? '')
                .toString()
                .toLowerCase();
        final testName = (req['test_name'] ?? '').toString().toLowerCase();
        final query = _labSearchQuery.toLowerCase();
        return patientName.contains(query) ||
            patientId.contains(query) ||
            testName.contains(query);
      });

      if (!matchesSearch) continue;

      bool matchesStatus = false;
      if (_labStatusFilter == 'All') {
        matchesStatus = true;
      } else if (_labStatusFilter == 'Pending') {
        matchesStatus = groupReqs.any((req) {
          final reqStatus = req['status'] ?? 'Pending';
          return reqStatus == 'Pending' || reqStatus == 'Sample Collected';
        });
      } else {
        matchesStatus = groupReqs.any((req) {
          final reqStatus = req['status'] ?? 'Pending';
          return reqStatus == _labStatusFilter;
        });
      }

      if (!matchesStatus) continue;

      filteredGroups.add(groupReqs);
    }

    filteredGroups.sort((a, b) {
      final aDateStr = a.first['created_at']?.toString() ?? '';
      final bDateStr = b.first['created_at']?.toString() ?? '';
      if (aDateStr.isEmpty || bDateStr.isEmpty) return 0;
      return bDateStr.compareTo(aDateStr);
    });

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16.0 : 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Lab Reports',
                      style: TextStyle(
                        fontSize: isMobile ? 22 : 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Track sent lab test requests and observed results received from laboratory.',
                      style: TextStyle(
                        color: AppTheme.textSecondaryColor,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.refresh, color: AppTheme.primaryColor),
                onPressed: _fetchLabReports,
                tooltip: 'Refresh Reports',
              ),
            ],
          ),
          const SizedBox(height: 24),

          // ─── Lab Summary Stats Row ──────────────────────────────────────
          Builder(
            builder: (context) {
              final now = DateTime.now();

              // Group by consultation_id to find partially completed reports
              final Map<String, List<Map<String, dynamic>>> groups = {};
              for (final req in _labReports) {
                final String groupKey =
                    req['consultation_id']?.toString() ?? 'single_${req['id']}';
                if (!groups.containsKey(groupKey)) {
                  groups[groupKey] = [];
                }
                groups[groupKey]!.add(req);
              }

              final int partiallyCompleted = groups.values.where((groupReqs) {
                final totalTests = groupReqs.length;
                final completedTests = groupReqs
                    .where((r) => r['status'] == 'Completed')
                    .length;
                return completedTests > 0 && completedTests < totalTests;
              }).length;

              final int pending = _labReports.where((r) {
                final s = (r['status'] ?? '').toString();
                return s != 'Completed';
              }).length;
              final int completed = _labReports
                  .where((r) => r['status'] == 'Completed')
                  .length;

              // Overdue = Pending/In-progress past estimated_completion_at
              final List<Map<String, dynamic>> overdueList = _labReports.where((
                r,
              ) {
                final s = r['status'] ?? '';
                if (s == 'Completed') return false;
                final estStr = r['estimated_completion_at'];
                if (estStr == null) return false;
                final est = DateTime.tryParse(estStr.toString());
                if (est == null) return false;
                return now.isAfter(est.toLocal());
              }).toList();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Stats Row
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final summaryCards = [
                        _buildLabSummaryCard(
                          label: 'Overdue',
                          count: overdueList.length,
                          icon: Icons.warning_amber_outlined,
                          color: Colors.red.shade700,
                          bgColor: Colors.red.shade50,
                          highlight: overdueList.isNotEmpty,
                          onTap: overdueList.isNotEmpty
                              ? () => setState(
                                  () => _showOverduePanel = !_showOverduePanel,
                                )
                              : null,
                          isActive: _showOverduePanel,
                        ),
                        _buildLabSummaryCard(
                          label: 'Pending',
                          count: pending,
                          icon: Icons.hourglass_empty_outlined,
                          color: const Color(0xFFE65100),
                          bgColor: Colors.orange.shade50,
                        ),
                        _buildLabSummaryCard(
                          label: 'Partially Completed',
                          count: partiallyCompleted,
                          icon: Icons.incomplete_circle_outlined,
                          color: Colors.amber.shade800,
                          bgColor: Colors.amber.shade50,
                        ),
                        _buildLabSummaryCard(
                          label: 'Completed',
                          count: completed,
                          icon: Icons.check_circle_outline,
                          color: Colors.green.shade700,
                          bgColor: Colors.green.shade50,
                        ),
                      ];

                      if (constraints.maxWidth < 500) {
                        return Column(
                          children: summaryCards
                              .map(
                                (card) => Padding(
                                  padding: const EdgeInsets.only(bottom: 12.0),
                                  child: SizedBox(
                                    width: double.infinity,
                                    child: card,
                                  ),
                                ),
                              )
                              .toList(),
                        );
                      } else if (constraints.maxWidth < 1050) {
                        final cardWidth = math.max(
                          0.0,
                          (constraints.maxWidth - 16) / 2,
                        );
                        return Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          children: summaryCards
                              .map(
                                (card) =>
                                    SizedBox(width: cardWidth, child: card),
                              )
                              .toList(),
                        );
                      } else {
                        final cardWidth = math.max(
                          0.0,
                          (constraints.maxWidth - (16 * 3)) / 4,
                        );
                        return Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          children: summaryCards
                              .map(
                                (card) =>
                                    SizedBox(width: cardWidth, child: card),
                              )
                              .toList(),
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 20),

                  // Overdue Alert Panel — shown only when toggled
                  if (_showOverduePanel && overdueList.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.red.shade200,
                          width: 1.5,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.access_time_filled,
                                color: Colors.red.shade700,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Overdue Lab Results — ${overdueList.length} test${overdueList.length > 1 ? 's' : ''} past estimated completion',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red.shade800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ...overdueList.map((req) {
                            final est = req['estimated_completion_at'] != null
                                ? DateTime.tryParse(
                                    req['estimated_completion_at'].toString(),
                                  )?.toLocal()
                                : null;
                            final overdueDuration = est != null
                                ? now.difference(est)
                                : null;
                            final overdueText = overdueDuration != null
                                ? (overdueDuration.inHours >= 24
                                      ? '${overdueDuration.inDays}d ${overdueDuration.inHours.remainder(24)}h overdue'
                                      : (overdueDuration.inHours > 0
                                            ? '${overdueDuration.inHours}h ${overdueDuration.inMinutes.remainder(60)}m overdue'
                                            : '${overdueDuration.inMinutes}m overdue'))
                                : 'Overdue';

                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.red.shade100),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 6,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: Colors.red.shade400,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${req['patient_name'] ?? 'Unknown'} (${req['patient_display_id'] ?? req['patient_id'] ?? ''})',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.science,
                                              size: 12,
                                              color: Colors.grey.shade600,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              req['test_name'] ?? '',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color:
                                                    AppTheme.textSecondaryColor,
                                              ),
                                            ),
                                            if (req['priority'] != null &&
                                                req['priority'] !=
                                                    'Normal') ...[
                                              const SizedBox(width: 8),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 1,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color:
                                                      req['priority'] ==
                                                          'Emergency'
                                                      ? Colors.red.shade100
                                                      : Colors.orange.shade100,
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  req['priority'],
                                                  style: TextStyle(
                                                    fontSize: 9,
                                                    fontWeight: FontWeight.bold,
                                                    color:
                                                        req['priority'] ==
                                                            'Emergency'
                                                        ? Colors.red.shade800
                                                        : Colors
                                                              .orange
                                                              .shade800,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        if (est != null)
                                          Text(
                                            'Was due: ${DateFormat('dd-MMM-yyyy hh:mm a').format(est)}',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.red.shade600,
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
                                      color: Colors.red.shade100,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      overdueText,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.red.shade800,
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

                  if (_showOverduePanel && overdueList.isNotEmpty)
                    const SizedBox(height: 20),
                ],
              );
            },
          ),

          // Search & Filter Panel
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.borderColor.withOpacity(0.5)),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final bool isNarrow = constraints.maxWidth < 750;
                final filterTabs = Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildLabFilterTab('All'),
                    _buildLabFilterTab('Pending'),
                    _buildLabFilterTab('Sample Collected'),
                    _buildLabFilterTab('Completed'),
                  ],
                );

                if (isNarrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFFCBD5E1),
                            width: 1.0,
                          ),
                        ),
                        child: TextField(
                          controller: _labSearchController,
                          onChanged: (v) => setState(() => _labSearchQuery = v),
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            hintText: 'Search by Patient Name, ID, or Test...',
                            hintStyle: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.textSecondaryColor,
                            ),
                            prefixIcon: const Icon(
                              Icons.search,
                              size: 18,
                              color: AppTheme.textSecondaryColor,
                            ),
                            suffixIcon: _labSearchQuery.isNotEmpty
                                ? MouseRegion(
                                    cursor: SystemMouseCursors.click,
                                    child: GestureDetector(
                                      onTap: () {
                                        _labSearchController.clear();
                                        setState(() => _labSearchQuery = '');
                                      },
                                      child: const Icon(
                                        Icons.close,
                                        size: 16,
                                        color: AppTheme.textSecondaryColor,
                                      ),
                                    ),
                                  )
                                : null,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            filled: false,
                            fillColor: Colors.transparent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      filterTabs,
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFFCBD5E1),
                            width: 1.0,
                          ),
                        ),
                        child: TextField(
                          controller: _labSearchController,
                          onChanged: (v) => setState(() => _labSearchQuery = v),
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            hintText: 'Search by Patient Name, ID, or Test...',
                            hintStyle: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.textSecondaryColor,
                            ),
                            prefixIcon: const Icon(
                              Icons.search,
                              size: 18,
                              color: AppTheme.textSecondaryColor,
                            ),
                            suffixIcon: _labSearchQuery.isNotEmpty
                                ? MouseRegion(
                                    cursor: SystemMouseCursors.click,
                                    child: GestureDetector(
                                      onTap: () {
                                        _labSearchController.clear();
                                        setState(() => _labSearchQuery = '');
                                      },
                                      child: const Icon(
                                        Icons.close,
                                        size: 16,
                                        color: AppTheme.textSecondaryColor,
                                      ),
                                    ),
                                  )
                                : null,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            filled: false,
                            fillColor: Colors.transparent,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    filterTabs,
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 24),

          // Reports List
          if (filteredGroups.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(40.0),
                child: Column(
                  children: [
                    Icon(
                      Icons.science_outlined,
                      size: 64,
                      color: Colors.grey.withOpacity(0.3),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'No lab reports found matching filters',
                      style: TextStyle(color: AppTheme.textSecondaryColor),
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: filteredGroups.length,
              itemBuilder: (context, index) {
                final groupReqs = filteredGroups[index];
                return _buildLabReportGroupCard(groupReqs, isMobile);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildLabSummaryCard({
    required String label,
    required int count,
    required IconData icon,
    required Color color,
    required Color bgColor,
    bool highlight = false,
    VoidCallback? onTap,
    bool isActive = false,
  }) {
    return MouseRegion(
      cursor: onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          decoration: BoxDecoration(
            color: isActive ? color.withOpacity(0.15) : bgColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isActive
                  ? color
                  : (highlight
                        ? color.withOpacity(0.6)
                        : color.withOpacity(0.2)),
              width: isActive || highlight ? 1.5 : 1,
            ),
            boxShadow: isActive || highlight
                ? [
                    BoxShadow(
                      color: color.withOpacity(0.18),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : [],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      count.toString(),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 11,
                              color: color.withOpacity(0.8),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (onTap != null) ...[
                          const SizedBox(width: 4),
                          Icon(
                            isActive ? Icons.expand_less : Icons.expand_more,
                            size: 14,
                            color: color.withOpacity(0.7),
                          ),
                        ],
                      ],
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

  Widget _buildLabFilterTab(String label) {
    final isActive = _labStatusFilter == label;
    return InkWell(
      onTap: () => setState(() => _labStatusFilter = label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isActive ? AppTheme.primaryColor : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive ? AppTheme.primaryColor : AppTheme.borderColor,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.white : AppTheme.textSecondaryColor,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildLabReportGroupCard(
    List<Map<String, dynamic>> groupReqs,
    bool isMobile,
  ) {
    final firstReq = groupReqs.first;
    final patientName = firstReq['patient_name'] ?? 'Unknown';
    final patientId =
        firstReq['patient_display_id'] ??
        firstReq['patient_id']?.toString() ??
        '--';
    final patientGender = firstReq['patient_gender'] ?? '--';
    final patientAge = firstReq['patient_age'] ?? '--';
    final doctor = firstReq['doctor_name'] ?? 'Doctor';
    final DateTime? createdLocal = firstReq['created_at'] != null
        ? DateTime.tryParse(firstReq['created_at'].toString())?.toLocal()
        : null;
    final String orderedDateStr = createdLocal != null
        ? DateFormat('dd-MMM-yyyy').format(createdLocal)
        : '--';
    final String orderedTimeStr = createdLocal != null
        ? DateFormat('hh:mm a').format(createdLocal)
        : '--';

    final displayReqs = groupReqs.where((req) {
      final stage = _resolveDoctorLabTestStage(req);
      if (_labStatusFilter == 'All') return true;
      if (_labStatusFilter == 'Pending') return stage != 'Completed';
      if (_labStatusFilter == 'Completed') return stage == 'Completed';
      return stage == _labStatusFilter || (req['status'] ?? '') == _labStatusFilter;
    }).toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor.withOpacity(0.5)),
        boxShadow: AppTheme.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Patient Details Header (reference layout)
            Text(
              patientName.toString(),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$patientId • $patientGender • $patientAge yrs',
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textSecondaryColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Ordered by Dr. $doctor • $orderedDateStr $orderedTimeStr',
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.logoRed,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 16),

            // Patient Requested Tests Table
            const Text(
              'PATIENT REQUESTED TESTS',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppTheme.primaryColor,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              clipBehavior: Clip.antiAlias,
              child: LayoutBuilder(
                builder: (context, tableConstraints) {
                  final bool isCompactTable = tableConstraints.maxWidth < 520;
                  return Column(
                    children: [
                      if (!isCompactTable)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          color: const Color(0xFFF1F5F9),
                          child: const Row(
                            children: [
                              Expanded(
                                flex: 4,
                                child: Text(
                                  'Test Name',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF334155),
                                  ),
                                ),
                              ),
                              SizedBox(width: 12),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  'Status',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF334155),
                                  ),
                                ),
                              ),
                              SizedBox(width: 12),
                              SizedBox(
                                width: 132,
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    'Report View',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF334155),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ...displayReqs.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final req = entry.value;
                        final testName = (req['test_name'] ?? 'Lab Test').toString();
                        final stage = _resolveDoctorLabTestStage(req);
                        final col = _doctorLabStageColor(stage);
                        final isCompleted = stage == 'Completed';

                        final statusBadge = Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: col.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: col.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            stage,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: col,
                            ),
                          ),
                        );

                        final reportAction = isCompleted
                            ? OutlinedButton.icon(
                                onPressed: () =>
                                    _showDoctorLabTestReportDialog(req),
                                icon: const Icon(
                                  Icons.visibility_outlined,
                                  size: 15,
                                ),
                                label: const Text(
                                  'View Report',
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppTheme.primaryColor,
                                  side: BorderSide(
                                    color: AppTheme.primaryColor.withValues(
                                      alpha: 0.5,
                                    ),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                              )
                            : Text(
                                'Awaiting Result',
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade500,
                                  fontStyle: FontStyle.italic,
                                ),
                              );

                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: idx.isEven
                                ? Colors.white
                                : const Color(0xFFFAFAFC),
                            border: Border(
                              top: (idx == 0 && isCompactTable)
                                  ? BorderSide.none
                                  : const BorderSide(color: Color(0xFFE2E8F0)),
                            ),
                          ),
                          child: isCompactTable
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      testName,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.textPrimaryColor,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Flexible(child: statusBadge),
                                        const SizedBox(width: 8),
                                        reportAction,
                                      ],
                                    ),
                                  ],
                                )
                              : Row(
                                  children: [
                                    Expanded(
                                      flex: 4,
                                      child: Text(
                                        testName,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.textPrimaryColor,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      flex: 3,
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: statusBadge,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    SizedBox(
                                      width: 132,
                                      child: Align(
                                        alignment: Alignment.centerRight,
                                        child: reportAction,
                                      ),
                                    ),
                                  ],
                                ),
                        );
                      }),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _doctorPatientDetailItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.textSecondaryColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimaryColor,
          ),
        ),
      ],
    );
  }

  void _showDoctorLabTestReportDialog(Map<String, dynamic> req) {
    final rawAttachment = (req['attachment_url'] ?? '').toString().trim();
    final isRealUrl =
        rawAttachment.startsWith('http://') ||
        rawAttachment.startsWith('https://');
    final effectiveUrl = isRealUrl
        ? rawAttachment
        : '${LabController().baseUrl}/lab/requests/${req['id']}/pdf';
    final testName = (req['test_name'] ?? 'Lab').toString();
    final displayName = 'Lab_Report_${req['id']}.pdf';

    showDocumentViewer(
      context,
      effectiveUrl,
      '$testName Report',
      fileName: displayName,
    );
  }

  String _resolveDoctorLabTestStage(Map<String, dynamic> req) {
    final status = (req['status'] ?? '').toString().trim();
    if (status == 'Completed') return 'Completed';
    final raw = (req['sample_status'] ?? '').toString().trim();
    switch (raw) {
      case 'Completed':
      case 'Report Verified':
      case 'Report Finalized':
        return 'Completed';
      case 'Sample Accepted':
      case 'Process Started':
      case 'Processing':
      case 'Processing Started':
      case 'Processing Completed':
      case 'Result Entered':
        return 'Process Started';
      case 'Sample Verified':
        return 'Sample Verified';
      case 'In Transit':
      case 'Sample Dispatched to Lab':
      case 'Received in Lab':
      case 'Sample Received':
        return 'Sample Received';
      case 'Collected':
      case 'Sample Collected':
        return 'Sample Collected';
      case 'Rejected':
      case 'Sample Rejected':
        return 'Sample Rejected';
      case 'Fees Payment Pending':
      case 'Payment Pending':
        return 'Fees Payment Pending';
      case 'Ordered':
      case 'Barcode Generated':
      case 'Sample Collection Pending':
      case 'Sample Collection Started':
        return 'Sample Collection Pending';
      default:
        if (raw.isNotEmpty) return raw;
        if (status.isNotEmpty && status != 'Pending') return status;
        return 'Sample Collection Pending';
    }
  }

  Color _doctorLabStageColor(String stage) {
    switch (stage) {
      case 'Completed':
        return const Color(0xFF16A34A);
      case 'Process Started':
        return const Color(0xFF7C3AED);
      case 'Sample Verified':
      case 'Sample Received':
        return const Color(0xFF0284C7);
      case 'Sample Collected':
        return AppTheme.secondaryColor;
      case 'Fees Payment Pending':
        return const Color(0xFFD97706);
      case 'Sample Rejected':
        return Colors.red.shade700;
      default:
        return AppTheme.primaryColor;
    }
  }

  Widget _buildDoctorConsultationProgressStrip(
    List<Map<String, dynamic>> groupReqs,
  ) {
    final total = groupReqs.length;
    final completedCount = groupReqs
        .where((r) => _resolveDoctorLabTestStage(r) == 'Completed')
        .length;
    final ratio = total > 0 ? completedCount / total : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'LAB TESTING PROGRESS',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
                color: AppTheme.textSecondaryColor,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$completedCount/$total Completed',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: completedCount == total && total > 0
                    ? const Color(0xFF16A34A)
                    : AppTheme.primaryColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 5,
            backgroundColor: const Color(0xFFE2E8F0),
            valueColor: AlwaysStoppedAnimation<Color>(
              completedCount == total && total > 0
                  ? const Color(0xFF16A34A)
                  : AppTheme.primaryColor,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: groupReqs.map((r) {
            final name = (r['test_name'] ?? 'Lab Test').toString();
            final stage = _resolveDoctorLabTestStage(r);
            final col = _doctorLabStageColor(stage);
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: col.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: col.withValues(alpha: 0.35)),
              ),
              child: Text(
                '$name • $stage',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: col,
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildGroupTestItem(Map<String, dynamic> req, bool isMobile) {
    final int testId = req['id'] is int
        ? req['id']
        : int.parse(req['id'].toString());
    final testName = req['test_name'] ?? 'Lab Test';
    final status = req['status'] ?? 'Pending';
    final effectiveStage = _resolveDoctorLabTestStage(req);
    final isCompleted = effectiveStage == 'Completed';
    final isExpanded = _expandedTestIds.contains(testId);

    final lowerTestName = testName.toString().toLowerCase();
    final isXrayOrImage =
        lowerTestName.contains('x-ray') ||
        lowerTestName.contains('xray') ||
        lowerTestName.contains('ultrasound') ||
        lowerTestName.contains('mri') ||
        lowerTestName.contains('scan') ||
        lowerTestName.contains('image') ||
        lowerTestName.contains('usg');

    String imageAsset = 'assets/image/chest_xray.png';
    if (lowerTestName.contains('ultrasound') || lowerTestName.contains('usg')) {
      imageAsset = 'assets/image/ultrasound.png';
    }

    final Color statusColor = _doctorLabStageColor(effectiveStage);
    final Color statusBg = statusColor.withValues(alpha: 0.1);
    final IconData statusIcon = isCompleted
        ? Icons.check_circle_outline
        : effectiveStage == 'Sample Rejected'
            ? Icons.error_outline
            : effectiveStage == 'Process Started' ||
                    effectiveStage == 'Sample Verified' ||
                    effectiveStage == 'Sample Received' ||
                    effectiveStage == 'Sample Collected'
                ? Icons.hourglass_top_outlined
                : Icons.pending_actions_outlined;

    List resultsList = [];
    if (req['result_details'] != null) {
      if (req['result_details'] is String) {
        try {
          resultsList = jsonDecode(req['result_details']);
        } catch (_) {}
      } else if (req['result_details'] is List) {
        resultsList = req['result_details'];
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.borderColor.withOpacity(0.8)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: statusColor),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: isCompleted
                        ? () {
                            setState(() {
                              if (isExpanded) {
                                _expandedTestIds.remove(testId);
                              } else {
                                _expandedTestIds.add(testId);
                              }
                            });
                          }
                        : null,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: isMobile ? 12.0 : 16.0,
                        vertical: 14.0,
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: statusBg,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              statusIcon,
                              color: statusColor,
                              size: 16,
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
                                        testName,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: AppTheme.textPrimaryColor,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: statusBg,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        effectiveStage,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: statusColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (req['target_tat_minutes'] != null) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    'Duration: ${_formatDuration(req['target_tat_minutes'] is int ? req['target_tat_minutes'] as int : int.tryParse(req['target_tat_minutes']?.toString() ?? '') ?? 0)}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.textSecondaryColor,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                                if (status != 'Completed') ...[
                                  if (req['queue_position'] != null) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      'Queue Position: #${req['queue_position']}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.primaryColor,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                  if (req['estimated_completion_at'] !=
                                      null) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      'Est Completion: ${DateFormat('dd-MMM-yyyy hh:mm a').format(DateTime.parse(req['estimated_completion_at']).toLocal())}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.secondaryColor,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                  if (req['scheduled_start_override'] !=
                                      null) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      'Rescheduled: ${DateFormat('dd-MMM-yyyy').format(DateTime.parse(req['scheduled_start_override']).toLocal())}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.blue,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                  if (req['technician_name'] != null ||
                                      req['machine_name'] != null) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      'Resources: ${req['technician_name'] ?? 'Unassigned'} • ${req['machine_name'] ?? 'Unassigned'}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.textPrimaryColor,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                  if (req['schedule_status'] != null &&
                                      req['schedule_status'] !=
                                          'Scheduled') ...[
                                    const SizedBox(height: 2),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            req['schedule_status'] ==
                                                'Waiting for Technician'
                                            ? Colors.purple.shade50
                                            : Colors.teal.shade50,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        req['schedule_status'],
                                        style: TextStyle(
                                          fontSize: 9,
                                          color:
                                              req['schedule_status'] ==
                                                  'Waiting for Technician'
                                              ? Colors.purple.shade800
                                              : Colors.teal.shade800,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (req['priority'] != null &&
                                      req['priority'] != 'Normal') ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      'Priority: ${req['priority']}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: req['priority'] == 'Emergency'
                                            ? Colors.red.shade700
                                            : Colors.orange.shade700,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                  if (req['delay_reason'] != null &&
                                      req['delay_reason']
                                          .toString()
                                          .isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.red.shade50,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        'Delay Issue: ${req['delay_reason']}',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: Colors.red,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ] else ...[
                                  if (req['actual_tat_minutes'] != null) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      'Actual TAT: ${req['actual_tat_minutes']} mins (${req['completion_status'] ?? 'On Time'})',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.green,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: statusBg,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: statusColor.withOpacity(0.2),
                                width: 0.5,
                              ),
                            ),
                            child: Text(
                              status,
                              style: TextStyle(
                                color: statusColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 10,
                              ),
                            ),
                          ),
                          if (isCompleted) ...[
                            const SizedBox(width: 8),
                            Icon(
                              isExpanded
                                  ? Icons.keyboard_arrow_up
                                  : Icons.keyboard_arrow_down,
                              color: AppTheme.textSecondaryColor,
                              size: 18,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (isCompleted && isExpanded)
                    Container(
                      padding: EdgeInsets.only(
                        left: isMobile ? 12 : 16,
                        right: isMobile ? 12 : 16,
                        bottom: 16,
                      ),
                      color: Colors.white,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Divider(
                            height: 16,
                            color: AppTheme.borderColor,
                          ),
                          if (isXrayOrImage) ...[
                            const Text(
                              'DIAGNOSTIC IMAGING VISUALIZATION (PACS):',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryColor,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              height: 280,
                              decoration: BoxDecoration(
                                color: Colors.black,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.grey.shade900,
                                  width: 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.3),
                                    blurRadius: 8,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Stack(
                                children: [
                                  Center(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Image.asset(
                                        imageAsset,
                                        fit: BoxFit.contain,
                                        width: double.infinity,
                                        height: double.infinity,
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 12,
                                    left: 12,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'PATIENT ID: ${req['patient_display_id'] ?? 'SPMC'}',
                                          style: const TextStyle(
                                            color: Colors.greenAccent,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                        Text(
                                          'NAME: ${req['patient_name']?.toString().toUpperCase() ?? ''}',
                                          style: const TextStyle(
                                            color: Colors.greenAccent,
                                            fontSize: 10,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                        Text(
                                          'SEX: ${req['patient_gender'] ?? ''}  AGE: ${req['patient_age'] ?? ''}Y',
                                          style: const TextStyle(
                                            color: Colors.greenAccent,
                                            fontSize: 10,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Positioned(
                                    top: 12,
                                    right: 12,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          testName.toString().toUpperCase(),
                                          style: const TextStyle(
                                            color: Colors.greenAccent,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                        const Text(
                                          'GE PACS DICOM v4.2',
                                          style: TextStyle(
                                            color: Colors.greenAccent,
                                            fontSize: 10,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                        const Text(
                                          'W: 400 L: 40',
                                          style: TextStyle(
                                            color: Colors.greenAccent,
                                            fontSize: 10,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 12,
                                    left: 12,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withOpacity(0.6),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Text(
                                        'L',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          fontFamily: 'monospace',
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 12,
                                    right: 12,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.primaryColor
                                            .withOpacity(0.8),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: const [
                                          Icon(
                                            Icons.zoom_in,
                                            color: Colors.white,
                                            size: 12,
                                          ),
                                          SizedBox(width: 4),
                                          Text(
                                            'PACS LIVE',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 9,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                          ],
                          const Text(
                            'OBSERVED VALUES (RECEIVED):',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (resultsList.isEmpty)
                            const Text(
                              'No parameter details available.',
                              style: TextStyle(
                                fontStyle: FontStyle.italic,
                                fontSize: 12,
                              ),
                            )
                          else if (isMobile)
                            Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppTheme.borderColor),
                              ),
                              child: Column(
                                children: List.generate(resultsList.length, (
                                  idx,
                                ) {
                                  final res = resultsList[idx];
                                  final param =
                                      res['parameter']?.toString() ?? '';
                                  final val = res['value']?.toString() ?? '';
                                  final unit = (res['unit']?.toString() ?? '')
                                      .trim();
                                  final refRange =
                                      (res['reference_range']?.toString() ?? '')
                                          .trim();
                                  final valueWithUnit = unit.isNotEmpty
                                      ? '$val $unit'
                                      : val;
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    decoration: idx < resultsList.length - 1
                                        ? const BoxDecoration(
                                            border: Border(
                                              bottom: BorderSide(
                                                color: Color(0xFFE2E8F0),
                                              ),
                                            ),
                                          )
                                        : null,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                param,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color:
                                                      AppTheme.textPrimaryColor,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Flexible(
                                              child: Text(
                                                valueWithUnit,
                                                textAlign: TextAlign.end,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color:
                                                      AppTheme.textPrimaryColor,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (refRange.isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            'Ref Range: $refRange',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color:
                                                  AppTheme.textSecondaryColor,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  );
                                }),
                              ),
                            )
                          else
                            Table(
                              columnWidths: const {
                                0: FlexColumnWidth(2),
                                1: FlexColumnWidth(1.5),
                                2: FlexColumnWidth(1),
                                3: FlexColumnWidth(1.5),
                              },
                              children: [
                                TableRow(
                                  decoration: BoxDecoration(
                                    color: AppTheme.getTableHeadingRowColor(
                                      context,
                                    ),
                                    border: Border(
                                      bottom: BorderSide(
                                        color: AppTheme.getBorderColor(context),
                                      ),
                                    ),
                                  ),
                                  children: [
                                    AppTheme.tableRowHeaderCell(
                                      context: context,
                                      label: 'Parameter',
                                      icon: Icons.science_outlined,
                                      padding: const EdgeInsets.all(8.0),
                                    ),
                                    AppTheme.tableRowHeaderCell(
                                      context: context,
                                      label: 'Observed Value',
                                      icon: Icons.biotech_outlined,
                                      padding: const EdgeInsets.all(8.0),
                                    ),
                                    AppTheme.tableRowHeaderCell(
                                      context: context,
                                      label: 'Unit',
                                      icon: Icons.straighten_outlined,
                                      padding: const EdgeInsets.all(8.0),
                                    ),
                                    AppTheme.tableRowHeaderCell(
                                      context: context,
                                      label: 'Reference Range',
                                      icon: Icons.rule_outlined,
                                      padding: const EdgeInsets.all(8.0),
                                    ),
                                  ],
                                ),
                                ...resultsList.map((res) {
                                  return TableRow(
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.all(8.0),
                                        child: Text(
                                          res['parameter'] ?? '',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(8.0),
                                        child: Text(
                                          res['value'] ?? '',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(8.0),
                                        child: Text(
                                          res['unit'] ?? '',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(8.0),
                                        child: Text(
                                          res['reference_range'] ?? '',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppTheme.textSecondaryColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                }),
                              ],
                            ),
                          if (req['remarks'] != null &&
                              req['remarks'].toString().isNotEmpty) ...[
                            const SizedBox(height: 16),
                            const Text(
                              'REMARKS / OBSERVATIONS:',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.textSecondaryColor,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              req['remarks'],
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                          if (req['attachment_url'] != null &&
                              req['attachment_url']
                                  .toString()
                                  .trim()
                                  .isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Builder(
                              builder: (_) {
                                final rawAtt = req['attachment_url']
                                    .toString()
                                    .trim();
                                final lowerAtt = rawAtt.toLowerCase();
                                final isRealUrl =
                                    lowerAtt.startsWith('http://') ||
                                    lowerAtt.startsWith('https://') ||
                                    lowerAtt.startsWith('/assets/') ||
                                    lowerAtt.startsWith('/api/');
                                final lastSeg =
                                    Uri.tryParse(
                                      rawAtt,
                                    )?.pathSegments.lastOrNull ??
                                    rawAtt;
                                final displayName = isRealUrl
                                    ? (lastSeg.toLowerCase() == 'pdf'
                                          ? '${(req['test_name'] ?? 'Lab').toString().replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}_Report_${req['id'] ?? ''}.pdf'
                                          : lastSeg.replaceFirst(
                                              RegExp(r'^\d{10,}_'),
                                              '',
                                            ))
                                    : rawAtt;
                                return InkWell(
                                  onTap: isRealUrl
                                      ? () => showDocumentViewer(
                                          context,
                                          rawAtt,
                                          '${req['test_name'] ?? 'Lab'} Report',
                                          fileName: displayName,
                                        )
                                      : null,
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.picture_as_pdf,
                                        color: isRealUrl
                                            ? AppTheme.primaryColor
                                            : Colors.red,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          isRealUrl
                                              ? 'Report Document: $displayName (Click to View)'
                                              : 'Report Document: $displayName',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: isRealUrl
                                                ? AppTheme.primaryColor
                                                : null,
                                            decoration: isRealUrl
                                                ? TextDecoration.underline
                                                : null,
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
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(int minutes) {
    if (minutes <= 0) return '';
    if (minutes < 60) {
      return '$minutes mins';
    }
    final double hours = minutes / 60.0;
    if (hours < 24) {
      if (minutes % 60 == 0) {
        final int h = minutes ~/ 60;
        return '$h ${h == 1 ? 'hr' : 'hrs'}';
      }
      return '${hours.toStringAsFixed(1)} hrs';
    }
    final double days = hours / 24.0;
    if (minutes % 1440 == 0) {
      final int wholeDays = minutes ~/ 1440;
      return '$wholeDays ${wholeDays == 1 ? 'day' : 'days'}';
    }
    return '${days.toStringAsFixed(1)} days';
  }
}
