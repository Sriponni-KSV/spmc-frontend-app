import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import '../core/routes/route_constants.dart';
import '../utils/app_theme.dart';
import '../utils/unsaved_changes_helper.dart';
import '../providers/auth_provider.dart';
import '../widgets/nurse_widgets.dart' hide PatientModel;
import '../controllers/patient_controller.dart';
import '../models/patient_model.dart';
import 'new_patient_registration.dart';
import 'patients_view.dart';
import 'appointments_view.dart';
import 'consultation_queue_view.dart';
import 'doctors_view.dart';
import '../widgets/access_denied_widget.dart';
import '../controllers/appointment_controller.dart';
import '../models/appointment_model.dart';
import '../utils/logout_helper.dart';
import '../models/user_model.dart';
import '../controllers/nurse/nurse_controller.dart';
import '../widgets/custom_dropdown_search.dart';
import 'front_desk_admission_counter.dart';
import '../widgets/user_profile_dialog.dart';
import 'billing_management_view.dart';
import '../utils/capitalize_formatter.dart';
import '../utils/modal_history_helper.dart';
import '../utils/sidebar_state.dart';
import '../utils/app_localizations.dart';
import '../widgets/app_top_bar_actions.dart';
import '../widgets/notifications_dialog.dart';
import '../utils/tamil_transliteration_helper.dart';
import '../providers/language_provider.dart';
import 'my_attendance_view.dart';
import 'insurance_management_screen.dart';

class FrontDeskDashboardScreen extends StatefulWidget {
  final int initialIndex;
  final bool isRegisteringPatient;
  final bool forceBooking;
  final PatientModel? existingPatient;
  final PatientModel? viewPatient;
  final bool isEditingProfile;
  const FrontDeskDashboardScreen({
    Key? key,
    this.initialIndex = 0,
    this.isRegisteringPatient = false,
    this.forceBooking = false,
    this.existingPatient,
    this.viewPatient,
    this.isEditingProfile = false,
  }) : super(key: key);

  @override
  State<FrontDeskDashboardScreen> createState() => _FrontDeskDashboardScreenState();
}

class _FrontDeskDashboardScreenState extends State<FrontDeskDashboardScreen> {
  int _selectedIndex = 0;
  bool _isRegisteringPatient = false;
  PatientModel? _patientToComplete;
  PatientModel? _viewPatient;
  bool _forceBookingForm = false;
  PatientModel? _selectedPatientForBooking;
  UserModel? _selectedDoctorForBooking;
  final FocusNode _mainFocusNode = FocusNode();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final List<int> _tabHistory = [];
  bool _isRestoringHistory = false;
  bool _isNavigatingBack = false;
  List<PatientModel> _dbPatients = [];
  String? _patientError;
  final PatientController _patientController = PatientController();
  final AppointmentController _appointmentController = AppointmentController();
  bool _isLoadingPatients = false;
  List<AppointmentModel> _dbAppointments = [];
  bool _isLoadingAppointments = false;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    _isRegisteringPatient = widget.isRegisteringPatient;
    _patientToComplete = widget.existingPatient;
    _viewPatient = widget.viewPatient;
    _forceBookingForm = widget.forceBooking;
    _fetchData();
  }

  @override
  void didUpdateWidget(covariant FrontDeskDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialIndex != oldWidget.initialIndex ||
        widget.isRegisteringPatient != oldWidget.isRegisteringPatient ||
        widget.forceBooking != oldWidget.forceBooking ||
        widget.existingPatient != oldWidget.existingPatient ||
        widget.viewPatient != oldWidget.viewPatient) {
      setState(() {
        if (!_isRestoringHistory && widget.initialIndex != oldWidget.initialIndex) {
          if (_tabHistory.isEmpty || _tabHistory.last != oldWidget.initialIndex) {
            _tabHistory.add(oldWidget.initialIndex);
            if (_tabHistory.length > 15) _tabHistory.removeAt(0);
          }
        }
        _isRestoringHistory = false;
        _selectedIndex = widget.initialIndex;
        _isRegisteringPatient = widget.isRegisteringPatient;
        _patientToComplete = widget.existingPatient;
        _viewPatient = widget.viewPatient;
        _forceBookingForm = widget.forceBooking;
      });
    }
  }

  Future<void> _fetchData() async {
    await Future.wait([_fetchPatients(), _fetchAppointments()]);
  }

  Future<void> _fetchAppointments() async {
    setState(() => _isLoadingAppointments = true);
    try {
      final appointments = await _appointmentController.fetchAppointments();
      if (mounted) setState(() => _dbAppointments = appointments);
    } catch (e) {
      debugPrint('Error fetching appointments: $e');
    } finally {
      if (mounted) setState(() => _isLoadingAppointments = false);
    }
  }

  Future<void> _fetchPatients() async {
    setState(() {
      _isLoadingPatients = true;
      _patientError = null;
    });
    try {
      final patients = await _patientController.fetchPatients();
      if (mounted) setState(() => _dbPatients = patients);
    } catch (e) {
      if (mounted) setState(() => _patientError = e.toString());
      debugPrint('Error fetching patients: $e');
    } finally {
      if (mounted) setState(() => _isLoadingPatients = false);
    }
  }

  @override
  void dispose() {
    _mainFocusNode.dispose();
    super.dispose();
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

  void _changePage(
    int index, {
    bool isRegistering = false,
    bool forceBooking = false,
    PatientModel? prefilledPatient,
  }) async {
    if (!mounted) return;
    if (UnsavedChangesHelper.hasUnsavedChanges) {
      if (index == 1 && isRegistering) {
        return;
      }
      final shouldLeave = await _confirmLeaveRegistration();
      if (!shouldLeave || !mounted) return;
      UnsavedChangesHelper.clear();
      setState(() {
        _isRegisteringPatient = false;
        _patientToComplete = null;
        _selectedIndex = index;
        if (index != 2) {
          _forceBookingForm = false;
          _selectedPatientForBooking = null;
          _selectedDoctorForBooking = null;
        } else if (forceBooking) {
          _forceBookingForm = true;
        }
      });
    } else {
      setState(() {
        _isRegisteringPatient = false;
        _patientToComplete = null;
        _selectedIndex = index;
        if (index != 2) {
          _forceBookingForm = false;
          _selectedPatientForBooking = null;
          _selectedDoctorForBooking = null;
        } else if (forceBooking) {
          _forceBookingForm = true;
        }
      });
    }
    switch (index) {
      case 0:
        context.go(AppRoutes.receptionDashboard);
        break;
      case 1:
        if (isRegistering) {
          context.go(
            AppRoutes.frontDeskNewPatient,
            extra: prefilledPatient ?? _patientToComplete,
          );
        } else {
          context.go(AppRoutes.frontDeskPatients);
        }
        break;
      case 2:
        if (forceBooking) {
          context.go(AppRoutes.frontDeskBookAppointment);
        } else {
          context.go(AppRoutes.frontDeskAppointments);
        }
        break;
      case 3:
        context.go(AppRoutes.frontDeskDoctors);
        break;
      case 4:
        context.go(AppRoutes.frontDeskAdmissionCounter);
        break;
      case 6:
        context.go(AppRoutes.frontDeskBilling);
        break;
      case 5:
        context.go(AppRoutes.frontDeskProfile);
        break;
      case 7:
        context.go(AppRoutes.frontDeskAttendance);
        break;
      case 8:
        context.go(AppRoutes.frontDeskConsultationQueue);
        break;
      case 9:
        context.go(AppRoutes.frontDeskInsurance);
        break;
      default:
        context.go(AppRoutes.receptionDashboard);
    }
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
          patients: _dbPatients.map((p) => p.toJson()).toList(),
          onNewPatient: () => _changePage(1, isRegistering: true),
          onBookAppointment: (patientMap) {
            if (patientMap != null) {
              setState(() => _selectedPatientForBooking = PatientModel.fromJson(patientMap));
            }
            _changePage(2, forceBooking: true);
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

  bool _isFormActive() {
    if (_isRegisteringPatient ||
        widget.isRegisteringPatient ||
        widget.isEditingProfile ||
        _patientToComplete != null ||
        widget.forceBooking) {
      return true;
    }
    try {
      final loc = GoRouterState.of(context).matchedLocation;
      if (loc.contains('new-patient') ||
          loc.contains('edit-patient') ||
          loc.contains('book-appointment')) {
        return true;
      }
    } catch (_) {}
    return false;
  }

  void _handleFrontDeskBack() {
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
      if (_isRegisteringPatient) {
        final patientToReturn = _patientToComplete;
        setState(() {
          _isRegisteringPatient = false;
          _patientToComplete = null;
          if (patientToReturn != null && patientToReturn.id != null) {
            _viewPatient = patientToReturn;
          }
        });
        if (patientToReturn != null && patientToReturn.id != null) {
          context.go(AppRoutes.frontDeskViewPatient, extra: patientToReturn);
        } else {
          context.go(AppRoutes.frontDeskPatients);
        }
        return;
      }
      if (_viewPatient != null) {
        setState(() => _viewPatient = null);
        context.go(AppRoutes.frontDeskPatients);
        return;
      }
      if (_forceBookingForm || widget.forceBooking) {
        setState(() => _forceBookingForm = false);
        context.go(AppRoutes.frontDeskAppointments);
        return;
      }
      if (widget.isEditingProfile) {
        context.go(AppRoutes.frontDeskProfile);
        return;
      }
      if (_tabHistory.isNotEmpty) {
        final prev = _tabHistory.removeLast();
        _isRestoringHistory = true;
        _changePage(prev);
        return;
      }
      if (_selectedIndex != 0) {
        _changePage(0);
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
    final bool isFormActive = _isFormActive();
    final bool isAtRootDashboard = _selectedIndex == 0 &&
        !isFormActive &&
        _viewPatient == null;

    return PopScope(
      key: const ValueKey('front_desk_dashboard'),
      canPop: isAtRootDashboard,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        _handleFrontDeskBack();
      },
      child: Scaffold(
        key: _scaffoldKey,
        resizeToAvoidBottomInset: false,
        backgroundColor: AppTheme.getBackgroundColor(context),
        drawer: isMobile ? Drawer(child: _buildSidebar(context, isMobile: true)) : null,
      floatingActionButton: null,
      body: SafeArea(
        child: Stack(
        children: [
          Row(
            children: [
              // Sidebar (only on desktop)
              if (!isMobile) _buildSidebar(context, isMobile: false),

              // Main Content Area
              Expanded(
                child: Column(
                  children: [
                    if (_selectedIndex != 0) _buildHeader(context, isMobile),
                    Expanded(child: _buildMainContent(isMobile)),
                  ],
                ),
              ),
            ],
          ),
          if (!isFormActive)
            CustomSpeedDial(
              isVisible: !isFormActive,
              children: [
                if (Provider.of<AuthProvider>(
                      context,
                      listen: false,
                    ).user?.hasPermission('add_patient') ??
                    false)
                  SpeedDialChild(
                    label: 'New Patient',
                    icon: Icons.person_add_alt_1_outlined,
                    color: AppTheme.dangerColor,
                    onTap: () => _changePage(1, isRegistering: true),
                  ),
                if (Provider.of<AuthProvider>(
                      context,
                      listen: false,
                    ).user?.hasPermission('book_appointment') ??
                    false)
                  SpeedDialChild(
                    label: 'Book Appointment',
                    icon: Icons.calendar_month_outlined,
                    color: const Color(0xFF0D5D9A),
                    onTap: () => _changePage(2, forceBooking: true),
                  ),
              ],
            ),
        ],
      ),
      ),
      ),
    );
  }

  Widget _buildMainContent(bool isMobile) {
    final user = Provider.of<AuthProvider>(context, listen: false).user;

    if (_isRegisteringPatient) {
      if (user?.hasPermission('add_patient') ?? false) {
        return NewPatientRegistrationView(
          key: ValueKey('front_desk_reg_${_patientToComplete?.id ?? 'new'}'),
          existingPatient: _patientToComplete,
          onBack: () {
            final patientToReturn = _patientToComplete;
            setState(() {
              _isRegisteringPatient = false;
              _patientToComplete = null;
              if (patientToReturn != null && patientToReturn.id != null) {
                _viewPatient = patientToReturn;
              }
            });
            if (patientToReturn != null && patientToReturn.id != null) {
              context.go(
                AppRoutes.frontDeskViewPatient,
                extra: patientToReturn,
              );
            } else {
              context.go(AppRoutes.frontDeskPatients);
            }
            _fetchPatients();
          },
        );
      }
      return const AccessDeniedWidget();
    }
    switch (_selectedIndex) {
      case 0:
        return _buildDashboardView(isMobile);
      case 1:
        if (user?.hasPermission('view_patients') ?? false) {
          return PatientsView(
            patients: _dbPatients,
            isLoading: _isLoadingPatients,
            error: _patientError,
            initialSelectedPatient: _viewPatient,
            onRegisterPatient: ([prefilledPatient]) {
              setState(() {
                _patientToComplete = prefilledPatient;
              });
              _changePage(1, isRegistering: true, prefilledPatient: prefilledPatient);
            },
            onCompleteProfile: (patient) {
              context.go(AppRoutes.frontDeskEditPatient, extra: patient);
            },
            onBookAppointment: (patient) {
              setState(() => _selectedPatientForBooking = patient);
              _changePage(2, forceBooking: true);
            },
            onRefresh: _fetchPatients,
          );
        }
        return const AccessDeniedWidget();
      case 2:
        if (user?.hasPermission('book_appointment') ?? false) {
          return AppointmentsView(
            key: const ValueKey('front_desk_appointments_tab_view'),
            startWithBookingForm: _forceBookingForm || widget.forceBooking,
            initialPatient: _selectedPatientForBooking,
            initialDoctor: _selectedDoctorForBooking,
          );
        }
        return const AccessDeniedWidget();
      case 3:
        return DoctorsView(
          onBookAppointment: (doctor) {
            setState(() => _selectedDoctorForBooking = doctor);
            _changePage(2, forceBooking: true);
          },
        );
      case 4:
        if (user?.hasPermission('ipd_admission_counter') ?? false) {
          return const FrontDeskAdmissionCounterView();
        }
        return const AccessDeniedWidget();
      case 5:
        return FrontDeskProfileView(isEditing: widget.isEditingProfile);
      case 6:
        if (user?.hasPermission('op_billing') ?? false) {
          return const BillingManagementView();
        }
        return const AccessDeniedWidget();
      case 7:
        return MyAttendanceView(isMobile: isMobile);
      case 8:
        return ConsultationQueueView(isMobile: isMobile);
      case 9:
        return const InsuranceManagementScreen();
      default:
        return _buildDashboardView(isMobile);
    }
  }

  Widget _buildDashboardView(bool isMobile) {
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
          child: _buildBannerTopBar(isMobile),
        ),
        // Scrollable Content
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(isMobile ? 16.0 : 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildGreeting(isMobile),
                SizedBox(height: isMobile ? 16 : 24),
                _buildStatsRow(isMobile),
                SizedBox(height: isMobile ? 16 : 24),
                if (isMobile) ...[
                  _buildAlertsSection(isMobile),
                  const SizedBox(height: 16),
                  _buildRecentPatients(isMobile),
                  const SizedBox(height: 16),
                  _buildUpcomingAppointments(isMobile),
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 2,
                        child: Column(
                          children: [
                            _buildAlertsSection(isMobile),
                            const SizedBox(height: 24),
                            _buildRecentPatients(isMobile),
                          ],
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        flex: 1,
                        child: Column(
                          children: [_buildUpcomingAppointments(isMobile)],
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

  Widget _buildSidebar(BuildContext context, {bool isMobile = false}) {
    final isDark = AppTheme.isDark(context);

    return ValueListenableBuilder<bool>(
      valueListenable: SidebarState.isCollapsed,
      builder: (context, isSidebarCollapsed, _) {
        final effectiveCollapsed = isMobile ? false : isSidebarCollapsed;
        final width = isMobile ? double.infinity : (effectiveCollapsed ? 76.0 : 275.0);

        return Consumer<AuthProvider>(
          builder: (context, auth, _) {
            final user = auth.user;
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
                        // Logo Section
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
                                        onPressed: () => SidebarState.setCollapsed(true),
                                        tooltip: 'Collapse Sidebar',
                                        icon: Icon(
                                          Icons.chevron_left_rounded,
                                          color: AppTheme.getTextSecondaryColor(context),
                                          size: 20,
                                        ),
                                        visualDensity: VisualDensity.compact,
                                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                        padding: EdgeInsets.zero,
                                      ),
                                  ],
                                ),
                        ),

                        // Navigation Items (Scrollable Area)
                        Expanded(
                          child: ListView(
                            physics: const ClampingScrollPhysics(),
                            padding: EdgeInsets.symmetric(
                              horizontal: showCollapsed ? 4 : 0,
                              vertical: 10,
                            ),
                            children: [
                              _buildSidebarItem(
                                0,
                                Icons.dashboard_outlined,
                                context.tr('dashboard', fallback: 'Dashboard'),
                                isMobile: isMobile,
                                isCollapsed: showCollapsed,
                              ),
                              if (user?.hasPermission('view_patients') ?? false)
                                _buildSidebarItem(
                                  1,
                                  Icons.people_outline,
                                  context.tr('patients', fallback: 'Patients'),
                                  isMobile: isMobile,
                                  isCollapsed: showCollapsed,
                                ),
                              if (user?.hasPermission('book_appointment') ?? false)
                                _buildSidebarItem(
                                  2,
                                  Icons.calendar_today_outlined,
                                  context.tr('appointments', fallback: 'Appointments'),
                                  isMobile: isMobile,
                                  isCollapsed: showCollapsed,
                                ),
                              _buildSidebarItem(
                                8,
                                Icons.queue_play_next_outlined,
                                'Consultation Queue',
                                isMobile: isMobile,
                                isCollapsed: showCollapsed,
                              ),
                              if ((user?.hasPermission('view_patients') ?? false) ||
                                  (user?.hasPermission('book_appointment') ?? false))
                                _buildSidebarItem(
                                  3,
                                  Icons.medical_services_outlined,
                                  context.tr('doctors', fallback: 'Doctors'),
                                  isMobile: isMobile,
                                  isCollapsed: showCollapsed,
                                ),
                              if (user?.hasPermission('ipd_admission_counter') ?? false)
                                _buildSidebarItem(
                                  4,
                                  Icons.assignment_turned_in_outlined,
                                  context.tr('admission_counter', fallback: 'Admission Counter'),
                                  isMobile: isMobile,
                                  isCollapsed: showCollapsed,
                                ),
                              if (user?.hasPermission('op_billing') ?? false)
                                _buildSidebarItem(
                                  6,
                                  Icons.receipt_long_outlined,
                                  context.tr('billing', fallback: 'Billing & Invoices'),
                                  isMobile: isMobile,
                                  isCollapsed: showCollapsed,
                                ),
                              if (false) // Insurance & TPA hidden for now
                                _buildSidebarItem(
                                  8,
                                  Icons.verified_user_outlined,
                                  'Insurance & TPA',
                                  isMobile: isMobile,
                                  isCollapsed: showCollapsed,
                                ),
                              _buildSidebarItem(
                                5,
                                Icons.person_outline,
                                context.tr('profile', fallback: 'Profile'),
                                isMobile: isMobile,
                                isCollapsed: showCollapsed,
                              ),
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

                        // User Profile Area at Bottom
                        Container(
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(color: AppTheme.getBorderColor(context), width: 1),
                            ),
                          ),
                          padding: EdgeInsets.symmetric(
                            horizontal: showCollapsed ? 8 : 16,
                            vertical: 14,
                          ),
                          child: user == null
                              ? const SizedBox.shrink()
                              : showCollapsed
                                  ? Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Tooltip(
                                          message: '${user.fullname} (${context.translateRole(user.role)})',
                                          preferBelow: false,
                                          child: InkWell(
                                            onTap: () => UserProfileDialog.show(context, user),
                                            borderRadius: BorderRadius.circular(18),
                                            child: CircleAvatar(
                                              backgroundColor: AppTheme.primaryColor,
                                              radius: 18,
                                              child: Text(
                                                user.fullname.isNotEmpty ? user.fullname[0].toUpperCase() : '?',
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
                                    )
                                  : Row(
                                      children: [
                                        Expanded(
                                          child: InkWell(
                                            onTap: () => UserProfileDialog.show(context, user),
                                            borderRadius: BorderRadius.circular(8),
                                            child: Row(
                                              children: [
                                                CircleAvatar(
                                                  backgroundColor: AppTheme.primaryColor,
                                                  radius: 18,
                                                  child: Text(
                                                    user.fullname.isNotEmpty ? user.fullname[0].toUpperCase() : '?',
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
                                                        user.fullname,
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
                                          onPressed: () => LogoutHelper.showLogoutConfirmation(
                                            context,
                                            auth,
                                          ),
                                        ),
                                      ],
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
      },
    );
  }

  Widget _buildSidebarItem(
    int index,
    IconData icon,
    String label, {
    bool isMobile = false,
    bool isCollapsed = false,
  }) {
    bool isSelected = _selectedIndex == index;
    return Tooltip(
      message: label,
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
        onTap: () => _changePage(index),
        borderRadius: BorderRadius.circular(10),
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
                    color: isSelected ? Colors.white : AppTheme.getTextSecondaryColor(context),
                    size: 20,
                  ),
                )
              : Row(
                  children: [
                    Icon(
                      icon,
                      color: isSelected ? Colors.white : AppTheme.getTextSecondaryColor(context),
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isSelected ? Colors.white : AppTheme.getTextPrimaryColor(context),
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isMobile) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.transparent,
      ),
      padding: EdgeInsets.only(
        left: isMobile ? 16 : 24,
        right: isMobile ? 16 : 24,
        top: isMobile ? 14 : 20,
        bottom: isMobile ? 8 : 0,
      ),
      child: _buildBannerTopBar(isMobile),
    );
  }

  Widget _buildBannerTopBar(bool isMobile) {
    final isDark = AppTheme.isDark(context);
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
          const SizedBox(width: 8),
        ],

        Expanded(
          child: InkWell(
            onTap: _showSearchOverlay,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppTheme.getCardColor(context),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.getBorderColor(context), width: 1.2),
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
                      context.tr('search_anything', fallback: 'Search anything...'),
                      style: TextStyle(
                        fontSize: 14,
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

        SizedBox(width: isMobile ? 10 : 12),
        const NotificationBellButton(
          subtitle: 'Appointment, admission & billing updates',
        ),
        SizedBox(width: isMobile ? 8 : 10),
        AppTopBarActions(
          showClock: !isMobile,
          liveClockWidget: const LiveClock(isDark: false),
        ),
      ],
    );
  }

  Widget _buildGreeting(bool isMobile) {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                user != null ? '${context.tr('welcome', fallback: 'Hello')}, ${user.rawFullname ?? ''}' : context.tr('dashboard', fallback: 'Dashboard'),
                style: isMobile
                    ? Theme.of(context).textTheme.displayLarge?.copyWith(fontSize: 22)
                    : Theme.of(context).textTheme.displayLarge,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          context.tr('system_overview', fallback: 'Welcome back! Here\'s your front desk overview'),
          style: TextStyle(
            color: AppTheme.getTextSecondaryColor(context),
            fontSize: isMobile ? 13 : 14,
          ),
        ),
      ],
    );
  }

  Widget _buildStatsRow(bool isMobile) {
    final int totalPatients = _dbPatients.length;
    final String today = DateFormat('dd/MM/yyyy').format(DateTime.now());
    final int todaysApptsCount = _dbAppointments
        .where(
          (a) =>
              (a.appointmentDate == today ||
                  a.appointmentDate.startsWith(today)) &&
              a.status.toLowerCase() != 'cancelled',
        )
        .length;

    final int checkedInToday = _dbAppointments
        .where(
          (a) =>
              (a.appointmentDate == today ||
                  a.appointmentDate.startsWith(today)) &&
              (a.status.toLowerCase() == 'checked in' ||
                  a.status.toLowerCase() == 'checked-in' ||
                  a.status.toLowerCase() == 'waiting'),
        )
        .length;

    if (isMobile) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  'Total Patients',
                  totalPatients.toString(),
                  'Registered registry',
                  Icons.people_outline,
                  Colors.blue,
                  isMobile,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatCard(
                  'Today\'s Appointments',
                  todaysApptsCount.toString(),
                  'Scheduled today',
                  Icons.calendar_today_outlined,
                  Colors.indigo,
                  isMobile,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: _buildStatCard(
              'Checked In',
              checkedInToday.toString(),
              'Arrived at clinic',
              Icons.check_circle_outline,
              Colors.green,
              isMobile,
            ),
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            'Total Patients',
            totalPatients.toString(),
            'Registered registry',
            Icons.people_outline,
            Colors.blue,
            isMobile,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildStatCard(
            'Today\'s Appointments',
            todaysApptsCount.toString(),
            'Scheduled today',
            Icons.calendar_today_outlined,
            Colors.indigo,
            isMobile,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildStatCard(
            'Checked In Patients',
            checkedInToday.toString(),
            'Arrived at clinic',
            Icons.check_circle_outline,
            Colors.green,
            isMobile,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    String change,
    IconData icon,
    Color color,
    bool isMobile,
  ) {
    String translatedTitle = title;
    if (title == 'Total Patients') {
      translatedTitle = context.tr('total_patients', fallback: title);
    } else if (title.contains('Appointments')) {
      translatedTitle = context.tr('upcoming_appointments', fallback: title);
    } else if (title.contains('Checked In')) {
      translatedTitle = context.tr('active_patients', fallback: title);
    }

    return StatCard(
      title: translatedTitle,
      value: value,
      subLabel: change,
      icon: icon,
      color: color,
      isMobile: isMobile,
    );
  }

  Widget _buildAlertsSection(bool isMobile) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 16 : 20),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.getBorderColor(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.error_outline,
                color: AppTheme.alertTextColor,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Front Desk Notifications',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: isMobile ? 16 : 17,
                    color: AppTheme.getTextPrimaryColor(context),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildAlertItem(
            AppTheme.infoBgColor,
            AppTheme.infoColor,
            'Check doctor slot schedules for updates before booking.',
            'Just now',
          ),
          const SizedBox(height: 10),
          _buildAlertItem(
            AppTheme.alertBgColor,
            AppTheme.alertTextColor,
            'Ensure all quick-registered patients complete profiles upon check-in.',
            '10 mins ago',
          ),
        ],
      ),
    );
  }

  Widget _buildAlertItem(Color bg, Color textColor, String text, String time) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text,
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w600,
              fontSize: 13,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            time,
            style: TextStyle(color: textColor.withOpacity(0.75), fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentPatients(bool isMobile) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.getBorderColor(context)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Recent Patients',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: isMobile ? 16 : 18,
                    color: AppTheme.getTextPrimaryColor(context),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton(
                onPressed: () => _changePage(1),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'View All',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_isLoadingPatients)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_dbPatients.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'No patients found',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            )
          else
            ..._dbPatients.take(4).map((p) {
              return _buildPatientItem(
                p.name,
                '${p.age}y • ${p.gender}',
                'Registered',
                p.isQuickRegister ? 'Quick' : 'Standard',
                p.isQuickRegister ? Colors.purple : Colors.blue,
              );
            }).toList(),
        ],
      ),
    );
  }

  Widget _buildPatientItem(
    String name,
    String info,
    String time,
    String status,
    Color statusColor,
  ) {
    final isTamil = Provider.of<LanguageProvider>(context).isTamil;
    final patientDisplayName = TamilTransliterationHelper.formatName(
      name,
      isTamil: isTamil,
      showBoth: true,
    );
    final String initial = name.trim().isNotEmpty
        ? name.trim().substring(0, 1).toUpperCase()
        : 'P';
    return Padding(
      padding: const EdgeInsets.only(bottom: 14.0),
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: CircleAvatar(
              backgroundColor: AppTheme.getAvatarColors(name)['bg'],
              child: Text(
                initial,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppTheme.getAvatarColors(name)['text'],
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
                  patientDisplayName,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppTheme.getTextPrimaryColor(context),
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                const SizedBox(height: 2),
                Text(
                  info,
                  style: TextStyle(
                    color: AppTheme.getTextSecondaryColor(context),
                    fontSize: 12,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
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
        ],
      ),
    );
  }

  Widget _buildUpcomingAppointments(bool isMobile) {
    final isTamil = Provider.of<LanguageProvider>(context).isTamil;
    final String today = DateFormat('dd/MM/yyyy').format(DateTime.now());
    final upcoming = _dbAppointments
        .where(
          (a) =>
              (a.appointmentDate == today ||
                  a.appointmentDate.startsWith(today)) &&
              a.status.toLowerCase() != 'cancelled',
        )
        .toList();

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.getBorderColor(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  context.tr('upcoming_appointments', fallback: "Today's Queue"),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: isMobile ? 16 : 18,
                    color: AppTheme.getTextPrimaryColor(context),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton(
                onPressed: () => _changePage(2),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  context.tr('view_all', fallback: 'View All'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_isLoadingAppointments)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(),
              ),
            )
          else if (upcoming.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  context.tr('no_appointments_today', fallback: 'No appointments for today'),
                  style: const TextStyle(color: Colors.grey),
                ),
              ),
            )
          else
            ...upcoming.take(5).map((appt) {
              Color badgeColor;
              switch (appt.status.toLowerCase()) {
                case 'checked in':
                  badgeColor = Colors.green;
                  break;
                case 'completed':
                  badgeColor = Colors.blue;
                  break;
                case 'in consultation':
                  badgeColor = Colors.orange;
                  break;
                default:
                  badgeColor = Colors.amber.shade700;
              }
              final patientDisplayName = TamilTransliterationHelper.formatName(
                appt.patientName,
                isTamil: isTamil,
                showBoth: true,
              );
              final doctorDisplayName = isTamil
                  ? 'மரு. ${TamilTransliterationHelper.transliterate(appt.doctorName)}'
                  : 'Dr. ${appt.doctorName}';
              return Padding(
                padding: const EdgeInsets.only(bottom: 14.0),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            patientDisplayName,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: AppTheme.getTextPrimaryColor(context),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$doctorDisplayName • ${appt.appointmentTime}',
                            style: TextStyle(
                              color: AppTheme.getTextSecondaryColor(context),
                              fontSize: 12,
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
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
                        color: badgeColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        appt.status,
                        style: TextStyle(
                          color: badgeColor,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
        ],
      ),
    );
  }
}

class FrontDeskProfileView extends StatefulWidget {
  final bool isEditing;
  const FrontDeskProfileView({Key? key, this.isEditing = false}) : super(key: key);

  @override
  State<FrontDeskProfileView> createState() => _FrontDeskProfileViewState();
}

class _FrontDeskProfileViewState extends State<FrontDeskProfileView> {
  bool _isEditingProfile = false;
  bool _isLoading = false;
  final NurseController _nurseController = NurseController();

  TextEditingController? __nameController;
  TextEditingController get _nameController => __nameController ??= TextEditingController();
  
  TextEditingController? __emailController;
  TextEditingController get _emailController => __emailController ??= TextEditingController();

  TextEditingController? __bioController;
  TextEditingController get _bioController => __bioController ??= TextEditingController();

  TextEditingController? __mobileController;
  TextEditingController get _mobileController => __mobileController ??= TextEditingController();

  TextEditingController? __shiftTypeController;
  TextEditingController get _shiftTypeController => __shiftTypeController ??= TextEditingController();

  TextEditingController? __slotStartController;
  TextEditingController get _slotStartController => __slotStartController ??= TextEditingController();

  TextEditingController? __slotEndController;
  TextEditingController get _slotEndController => __slotEndController ??= TextEditingController();

  List<String>? _availableDays;
  List<String>? _weeklyOffDays;
  List<String>? _specificLeaveDates;

  @override
  void initState() {
    super.initState();
    _isEditingProfile = widget.isEditing;
    _initControllers();
  }

  @override
  void didUpdateWidget(covariant FrontDeskProfileView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isEditing != oldWidget.isEditing) {
      setState(() {
        _isEditingProfile = widget.isEditing;
      });
    }
  }

  void _initControllers() {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    _nameController.text = user?.rawFullname ?? '';
    _emailController.text = user?.email ?? '';
    _bioController.text = user?.bio ?? '';
    _mobileController.text = user?.mobile ?? '';

    _shiftTypeController.text = (user?.shiftType != null && user!.shiftType!.isNotEmpty)
          ? user.shiftType!
          : 'Day Shift';
    _slotStartController.text = user?.shiftStartTime ?? '';
    _slotEndController.text = user?.shiftEndTime ?? '';

    _availableDays = user?.workingDays != null ? List.from(user!.workingDays!) : [];
    final allDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    _weeklyOffDays = allDays.where((d) => !_availableDays!.contains(d)).toList();
    
    _specificLeaveDates = user?.specificLeaveDates != null ? List.from(user!.specificLeaveDates!) : [];
  }

  @override
  void dispose() {
    __nameController?.dispose();
    __emailController?.dispose();
    __bioController?.dispose();
    __mobileController?.dispose();
    __shiftTypeController?.dispose();
    __slotStartController?.dispose();
    __slotEndController?.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    final bioText = _bioController.text.trim();
    if (bioText.isNotEmpty) {
      if (!RegExp(r'[a-zA-Z]').hasMatch(bioText)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bio / Professional Summary must contain letters and cannot consist only of special characters or numbers.'),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
        return;
      }
      if (bioText.length > 255) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bio / Professional Summary cannot exceed 255 characters.'),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
        return;
      }
    }

    final allDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    _weeklyOffDays = allDays
        .where((day) => !(_availableDays ?? []).contains(day))
        .toList();

    setState(() => _isLoading = true);
    try {
      final updatedUser = await _nurseController.updateProfile(
        fullname: _nameController.text,
        mobile: _mobileController.text,
        bio: _bioController.text,
        qualification: '',
        nursingRegistrationNumber: '',
        yearsOfExperience: '0',
        workingDays: _availableDays ?? [],
        shiftStartTime: _slotStartController.text,
        shiftEndTime: _slotEndController.text,
        shiftType: _shiftTypeController.text,
        registrationCertificate: '',
        weeklyOffDays: _weeklyOffDays ?? [],
        specificLeaveDates: _specificLeaveDates ?? [],
      );

      if (mounted) {
        Provider.of<AuthProvider>(context, listen: false).updateUser(updatedUser);
        setState(() {});
        GoRouter.of(context).go(AppRoutes.frontDeskProfile);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully!', style: TextStyle(color: Colors.white)),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _selectTime(BuildContext context, TextEditingController controller) async {
    final TimeOfDay? picked = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (picked != null && mounted) {
      controller.text = picked.format(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = MediaQuery.of(context).size.width < 900;
    if (_isEditingProfile) return _buildProfileEditView(isMobile);
    return _buildProfileDisplayView(isMobile);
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
                      'Profile',
                      style: Theme.of(context).textTheme.displayLarge?.copyWith(fontSize: 24),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Manage your personal details and duty schedule',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: AppTheme.getTextSecondaryColor(context),
                            fontSize: 12,
                          ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: () => GoRouter.of(context).go(AppRoutes.frontDeskProfileEdit),
                      icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.white),
                      label: const Text('Edit Profile', style: TextStyle(color: Colors.white)),
                      style: AppTheme.primaryButton.copyWith(
                        backgroundColor: MaterialStateProperty.all(AppTheme.logoRed),
                        minimumSize: MaterialStateProperty.all(const Size(double.infinity, 44)),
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
                          'Profile',
                          style: Theme.of(context).textTheme.displayLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Manage your personal details and duty schedule',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: AppTheme.getTextSecondaryColor(context),
                              ),
                        ),
                      ],
                    ),
                    ElevatedButton.icon(
                      onPressed: () => GoRouter.of(context).go(AppRoutes.frontDeskProfileEdit),
                      icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.white),
                      label: const Text('Edit Profile', style: TextStyle(color: Colors.white)),
                      style: AppTheme.primaryButton.copyWith(
                        backgroundColor: MaterialStateProperty.all(AppTheme.logoRed),
                        minimumSize: MaterialStateProperty.all(const Size(0, 48)),
                      ),
                    ),
                  ],
                ),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(AppTheme.paddingLarge),
            decoration: AppTheme.cardDecoration,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 110, height: 110,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(colors: [AppTheme.primaryColor, Color(0xFF1E3A8A)]),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          user?.rawFullname?.isNotEmpty == true ? user!.rawFullname![0].toUpperCase() : 'F',
                          style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ),
                    ),
                    const SizedBox(width: 32),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(user?.rawFullname ?? 'Front Desk', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF2D3748))),
                          const SizedBox(height: 8),
                          Text(
                            user?.role ?? 'Front Desk',
                            style: const TextStyle(
                              color: Color(0xFFC53030),
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (MediaQuery.sizeOf(context).width >= 750) ...[
                      const SizedBox(width: 12),
                      const ProfilePunchActionsBar(),
                    ],
                  ],
                ),
                if (MediaQuery.sizeOf(context).width < 750) ...[
                  const SizedBox(height: 16),
                  const ProfilePunchActionsBar(),
                ],
                const SizedBox(height: 24),
                const Divider(height: 1, color: Color(0xFFE2E8F0)),
                const SizedBox(height: 20),
                _buildDetailRow('Full Name', user?.rawFullname ?? '-', Icons.person_outline),
                _buildDetailRow('Staff ID', user?.staffUniqueId ?? '-', Icons.badge_outlined),
                _buildDetailRow('Email Address', user?.email ?? '-', Icons.alternate_email),
                _buildDetailRow('Mobile Number', user?.mobile ?? '-', Icons.phone_android_outlined),
                _buildDetailRow('Bio Summary', user?.bio ?? '-', Icons.description_outlined),
              ],
            ),
          ),
        ],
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
              color: const Color(0xFFF0F7FF),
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
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF718096)),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF2D3748)),
                ),
              ],
            ),
          ),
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
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF0F5A8E)),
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
    const sectionSpacing = SizedBox(height: 24);
    const fieldSpacing = SizedBox(height: 16);

    return StatefulBuilder(builder: (context, setLocalState) {
      return SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 16.0 : 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => GoRouter.of(context).go(AppRoutes.frontDeskProfile),
              borderRadius: BorderRadius.circular(8),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.arrow_back, color: AppTheme.primaryColor, size: 16),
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
            const Text(
              'Update Profile',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Modify your professional details and availability',
              style: TextStyle(
                color: Colors.black,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 32),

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
                                : 'F',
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
                            user?.rawFullname ?? 'Front Desk',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.getTextPrimaryColor(context),
                            ),
                          ),
                          if (user?.staffUniqueId != null && user!.staffUniqueId!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              user!.staffUniqueId!,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.getTextSecondaryColor(context),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                          const SizedBox(height: 2),
                          Text(
                            user?.role ?? 'Front Desk',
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
                  const SizedBox(height: 32),
                  if (isMobile) ...[
                    _buildProfileTextField('Full Name', _nameController, Icons.person_outline, isReadOnly: true),
                    fieldSpacing,
                    _buildProfileTextField('Email Address', _emailController, Icons.email_outlined, isReadOnly: true),
                    fieldSpacing,
                    _buildProfileTextField('Mobile Number', _mobileController, Icons.phone_android_outlined, isReadOnly: true),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: _buildProfileTextField('Full Name', _nameController, Icons.person_outline, isReadOnly: true),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildProfileTextField('Email Address', _emailController, Icons.email_outlined, isReadOnly: true),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildProfileTextField('Mobile Number', _mobileController, Icons.phone_android_outlined, isReadOnly: true),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 24),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('bio_summary', fallback: 'Bio Summary'),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _bioController,
                        maxLines: 3,
                        maxLength: 255,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\s.,\-]')),
                        ],
                        validator: (value) {
                          if (value != null && value.trim().isNotEmpty) {
                            if (!RegExp(r'[a-zA-Z]').hasMatch(value)) {
                              return 'Bio must contain letters and cannot consist only of special characters or numbers';
                            }
                            if (!RegExp(r'^[a-zA-Z0-9\s.,\-]+$').hasMatch(value)) {
                              return 'Special characters are not allowed';
                            }
                            if (value.length > 255) {
                              return 'Bio cannot exceed 255 characters';
                            }
                          }
                          return null;
                        },
                        style: TextStyle(
                          color: AppTheme.getTextPrimaryColor(context),
                          fontWeight: FontWeight.normal,
                        ),
                        decoration: InputDecoration(
                          counterText: '',
                          hintText: context.tr('bio_summary_hint', fallback: 'Share a brief summary of your expertise...'),
                          hintStyle: const TextStyle(color: Colors.grey, fontSize: 14),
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
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: _isLoading ? null : () => GoRouter.of(context).go(AppRoutes.frontDeskProfile),
                  style: AppTheme.cancelButton,
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 16),
                ElevatedButton(
                  onPressed: _isLoading ? null : _saveProfile,
                  style: AppTheme.primaryButton.copyWith(
                    backgroundColor: MaterialStateProperty.all(AppTheme.successColor),
                    padding: MaterialStateProperty.all(const EdgeInsets.symmetric(horizontal: 32, vertical: 16)),
                    minimumSize: MaterialStateProperty.all(const Size(130, 48)),
                    shape: MaterialStateProperty.all(
                      RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  child: _isLoading 
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('Save Changes', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ],
        ),
      );
    });
  }

  Widget _buildProfileTextField(String label, TextEditingController controller, IconData icon, {bool isReadOnly = false, bool isNumeric = false, int? maxLength, VoidCallback? onTap}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.black),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          readOnly: isReadOnly,
          keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
          textCapitalization: (!isNumeric && !isReadOnly) ? TextCapitalization.words : TextCapitalization.none,
          maxLength: maxLength,
          inputFormatters: isNumeric
              ? [FilteringTextInputFormatter.digitsOnly]
              : (isReadOnly ? null : [
                  FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z\s./,()\-]')),
                  const CapitalizeWordsInputFormatter(),
                ]),
          mouseCursor: onTap != null 
              ? SystemMouseCursors.click 
              : (isReadOnly ? SystemMouseCursors.forbidden : null),
          onTap: onTap,
          style: TextStyle(
            color: (isReadOnly && onTap == null) 
                ? AppTheme.getTextSecondaryColor(context).withOpacity(0.7) 
                : AppTheme.getTextPrimaryColor(context),
          ),
          decoration: InputDecoration(
            counterText: '',
            hintText: label,
            hintStyle: const TextStyle(color: Colors.grey, fontSize: 14),
            prefixIcon: Icon(icon, size: 20, color: AppTheme.iconColor),
            suffixIcon: (isReadOnly && onTap == null) ? const Icon(Icons.lock_outline, size: 16, color: Colors.grey) : null,
            fillColor: isReadOnly ? const Color(0xFFF7FAFC) : Colors.white,
            filled: true,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppTheme.borderColor)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppTheme.borderColor)),
          ),
        ),
      ],
    );
  }
}
