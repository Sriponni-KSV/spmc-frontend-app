import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../config/api_config.dart';
import '../controllers/notification_controller.dart';
import '../controllers/patient_portal_controller.dart';
import '../core/routes/route_constants.dart';
import '../providers/auth_provider.dart';
import '../controllers/loyalty_coins_controller.dart';
import '../utils/app_theme.dart';
import '../utils/logout_helper.dart';
import '../utils/sidebar_state.dart';
import '../widgets/app_top_bar_actions.dart';
import '../widgets/consultation_documents_view.dart';
import '../widgets/custom_dropdown_search.dart';
import '../widgets/discharge_summary_preview_dialog.dart';
import '../widgets/document_view_dialog.dart';
import '../widgets/monthly_membership_registration_dialog.dart';
import '../widgets/notifications_dialog.dart';
import '../widgets/nurse_widgets.dart' show LiveClock;

class PatientPortalScreen extends StatefulWidget {
  final int initialIndex;
  const PatientPortalScreen({super.key, this.initialIndex = 0});

  @override
  State<PatientPortalScreen> createState() => _PatientPortalScreenState();
}

class _PatientPortalScreenState extends State<PatientPortalScreen> {
  final PatientPortalController _controller = PatientPortalController();
  final NotificationController _notificationController = NotificationController();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  int _selectedIndex = 0;
  bool _isLoading = true;
  String? _errorMessage;

  Map<String, dynamic> _patient = {};
  Map<String, dynamic> _stats = {};
  Map<String, dynamic>? _activeAdmission;

  List<Map<String, dynamic>> _appointments = [];
  List<Map<String, dynamic>> _prescriptions = [];
  List<Map<String, dynamic>> _labReports = [];
  List<Map<String, dynamic>> _documents = [];
  List<Map<String, dynamic>> _dischargeSummaries = [];
  List<Map<String, dynamic>> _notifications = [];

  // Filter / Search states
  String _apptFilter = 'All'; // All, Upcoming, Completed, Cancelled
  String _apptSearch = '';
  String _rxFilter = 'All'; // All, OPD, IPD
  String _rxSearch = '';
  String _reportFilter = 'All'; // All, Lab Reports, Documents, Discharge
  String _reportSearch = '';

  String? _selectedApptId;
  String? _selectedRxItemKey;
  String? _selectedReportKey;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    _loadPortalData();
  }

  @override
  void didUpdateWidget(covariant PatientPortalScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialIndex != oldWidget.initialIndex) {
      _selectedIndex = widget.initialIndex;
    }
  }

  void _changePage(int index) {
    if (!mounted) return;
    setState(() => _selectedIndex = index);
    switch (index) {
      case 0:
        context.go(AppRoutes.patientDashboard);
        break;
      case 1:
        context.go(AppRoutes.patientAppointments);
        break;
      case 2:
        context.go(AppRoutes.patientPrescriptions);
        break;
      case 3:
        context.go(AppRoutes.patientReports);
        break;
      case 4:
        context.go(AppRoutes.patientProfile);
        break;
      case 6:
        context.go(AppRoutes.patientWallet);
        break;
      default:
        context.go(AppRoutes.patientDashboard);
    }
  }

  Future<void> _loadPortalData() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }
    try {
      final results = await Future.wait([
        _controller.fetchSummary(),
        _controller.fetchAppointments(),
        _controller.fetchPrescriptions(),
        _controller.fetchReports(),
        _notificationController.fetchNotifications(),
      ]);

      final summary = results[0] as Map<String, dynamic>;
      final appts = results[1] as List<Map<String, dynamic>>;
      final rxs = results[2] as List<Map<String, dynamic>>;
      final reportsData = results[3] as Map<String, dynamic>;
      final notifs = results[4] as List<Map<String, dynamic>>;

      if (!mounted) return;
      setState(() {
        _patient = Map<String, dynamic>.from(summary['patient'] ?? {});
        _stats = Map<String, dynamic>.from(summary['stats'] ?? {});
        _activeAdmission = summary['active_admission'] != null
            ? Map<String, dynamic>.from(summary['active_admission'])
            : null;
        _appointments = appts;
        _prescriptions = rxs;
        _labReports = List<Map<String, dynamic>>.from(
          (reportsData['lab_reports'] as List? ?? []).map(
            (e) => Map<String, dynamic>.from(e as Map),
          ),
        );
        _documents = List<Map<String, dynamic>>.from(
          (reportsData['documents'] as List? ?? []).map(
            (e) => Map<String, dynamic>.from(e as Map),
          ),
        );
        _dischargeSummaries = List<Map<String, dynamic>>.from(
          (reportsData['discharge_summaries'] as List? ?? []).map(
            (e) => Map<String, dynamic>.from(e as Map),
          ),
        );
        _notifications = notifs;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  String _formatDate(dynamic raw, {String fallback = '--'}) {
    if (raw == null) return fallback;
    final str = raw.toString().trim();
    if (str.isEmpty) return fallback;
    final dt = DateTime.tryParse(str);
    if (dt != null) {
      return DateFormat('dd MMM yyyy').format(dt.isUtc ? dt.toLocal() : dt);
    }
    return str;
  }

  String _formatDateTime(dynamic raw, {String fallback = '--'}) {
    if (raw == null) return fallback;
    final dt = DateTime.tryParse(raw.toString());
    if (dt != null) {
      return DateFormat(
        'dd MMM yyyy, hh:mm a',
      ).format(dt.isUtc ? dt.toLocal() : dt);
    }
    return raw.toString();
  }

  String get _pageTitle {
    switch (_selectedIndex) {
      case 0:
        return 'Patient Portal';
      case 1:
        return 'My Appointments';
      case 2:
        return 'Prescriptions';
      case 3:
        return 'Lab Reports & Records';
      case 4:
        return 'My Profile';
      case 6:
        return 'My Wallet';
      default:
        return 'Patient Portal';
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 900;
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.user;

    if (user != null && user.role != 'Patient') {
      return Scaffold(
        body: Center(child: Text('Please access your assigned staff portal.')),
      );
    }

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppTheme.getBackgroundColor(context),
      drawer: isMobile
          ? Drawer(child: _buildSidebar(context, isMobile: true))
          : null,
      body: SafeArea(
        child: Row(
          children: [
            if (!isMobile) _buildSidebar(context, isMobile: false),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => Column(
                  children: [
                    if (constraints.maxHeight > 90)
                      _buildHeader(context, isMobile),
                    Expanded(
                      child: _isLoading
                          ? const Center(child: CircularProgressIndicator())
                          : _errorMessage != null
                          ? _buildErrorState()
                          : RefreshIndicator(
                              onRefresh: _loadPortalData,
                              child: _buildMainContent(isMobile),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSidebar(BuildContext context, {required bool isMobile}) {
    final isDark = AppTheme.isDark(context);
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.user;

    return ValueListenableBuilder<bool>(
      valueListenable: SidebarState.isCollapsed,
      builder: (context, isCollapsed, _) {
        final effectiveCollapsed = isMobile ? false : isCollapsed;
        final width = isMobile
            ? double.infinity
            : (effectiveCollapsed ? 76.0 : 265.0);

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
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: ClipRect(
            child: LayoutBuilder(
              builder: (context, box) {
                final showCollapsed =
                    effectiveCollapsed || (!isMobile && box.maxWidth < 210);
                return Column(
                  children: [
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
                            ).withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                      child: showCollapsed
                          ? Center(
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
                            )
                          : Row(
                              children: [
                                Expanded(
                                  child: Center(
                                    child: Image.asset(
                                      'assets/image/full_logo.png',
                                      width: 110,
                                      height: 76,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, _, _) => Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Image.asset(
                                            'assets/image/sriPonniLogo.png',
                                            width: 38,
                                            height: 38,
                                            fit: BoxFit.contain,
                                            errorBuilder: (_, _, _) =>
                                                const Icon(
                                                  Icons.local_hospital_rounded,
                                                  color: AppTheme.primaryColor,
                                                  size: 32,
                                                ),
                                          ),
                                          const SizedBox(width: 8),
                                          const Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'SRI PONNI',
                                                style: TextStyle(
                                                  color: Color(0xFF991B1B),
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 13,
                                                  letterSpacing: 0.4,
                                                ),
                                              ),
                                              Text(
                                                'Medical Centre',
                                                style: TextStyle(
                                                  color: AppTheme.primaryColor,
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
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
                    Expanded(
                      child: ListView(
                        padding: EdgeInsets.symmetric(
                          horizontal: showCollapsed ? 4 : 0,
                          vertical: 10,
                        ),
                        children: [
                          _buildNavItem(
                            0,
                            Icons.dashboard_outlined,
                            'Overview',
                            isMobile,
                            showCollapsed,
                          ),
                          _buildNavItem(
                            1,
                            Icons.calendar_month_outlined,
                            'Appointments',
                            isMobile,
                            showCollapsed,
                          ),
                          _buildNavItem(
                            2,
                            Icons.medication_outlined,
                            'Prescriptions',
                            isMobile,
                            showCollapsed,
                          ),
                          _buildNavItem(
                            3,
                            Icons.science_outlined,
                            'Reports & Lab',
                            isMobile,
                            showCollapsed,
                          ),
                          _buildNavItem(
                            4,
                            Icons.person_outline,
                            'My Profile',
                            isMobile,
                            showCollapsed,
                          ),
                          _buildNavItem(
                            6,
                            Icons.account_balance_wallet_outlined,
                            'My Wallet',
                            isMobile,
                            showCollapsed,
                          ),
                        ],
                      ),
                    ),
                    if (showCollapsed && !isMobile)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(
                              color: AppTheme.getBorderColor(
                                context,
                              ).withValues(alpha: 0.6),
                            ),
                          ),
                        ),
                        child: Center(
                          child: IconButton(
                            onPressed: () => SidebarState.setCollapsed(false),
                            tooltip: 'Expand Sidebar',
                            icon: Icon(
                              Icons.chevron_right_rounded,
                              color: AppTheme.getTextSecondaryColor(context),
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    Container(
                      padding: EdgeInsets.all(showCollapsed ? 8 : 14),
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(
                            color: AppTheme.getBorderColor(
                              context,
                            ).withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                      child: showCollapsed
                          ? Column(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: AppTheme.primaryColor,
                                  child: Text(
                                    (user?.fullname.isNotEmpty ?? false)
                                        ? user!.fullname[0].toUpperCase()
                                        : 'P',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                IconButton(
                                  onPressed: () =>
                                      LogoutHelper.showLogoutConfirmation(
                                        context,
                                        auth,
                                      ),
                                  tooltip: 'Logout',
                                  icon: const Icon(
                                    Icons.logout_rounded,
                                    size: 18,
                                    color: AppTheme.dangerColor,
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: AppTheme.primaryColor,
                                  child: Text(
                                    (user?.fullname.isNotEmpty ?? false)
                                        ? user!.fullname[0].toUpperCase()
                                        : 'P',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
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
                                        user?.fullname ?? 'Patient',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: AppTheme.getTextPrimaryColor(
                                            context,
                                          ),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        user?.staffUniqueId?.isNotEmpty == true
                                            ? user!.staffUniqueId!
                                            : 'Patient Portal',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: AppTheme.getTextSecondaryColor(
                                            context,
                                          ),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () =>
                                      LogoutHelper.showLogoutConfirmation(
                                        context,
                                        auth,
                                      ),
                                  tooltip: 'Logout',
                                  icon: const Icon(
                                    Icons.logout_rounded,
                                    size: 18,
                                    color: AppTheme.dangerColor,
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
  }

  Widget _buildNavItem(
    int index,
    IconData icon,
    String title,
    bool isMobile,
    bool isCollapsed,
  ) {
    final isSelected = _selectedIndex == index;
    final isDark = AppTheme.isDark(context);

    final widgetTile = Container(
      margin: EdgeInsets.symmetric(
        horizontal: isCollapsed ? 6 : 12,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: isSelected
            ? AppTheme.primaryColor
            : (isDark ? Colors.transparent : Colors.transparent),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            if (isMobile) Navigator.pop(context);
            _changePage(index);
          },
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isCollapsed ? 0 : 14,
              vertical: 12,
            ),
            child: isCollapsed
                ? Center(
                    child: Icon(
                      icon,
                      size: 20,
                      color: isSelected
                          ? Colors.white
                          : AppTheme.getTextSecondaryColor(context),
                    ),
                  )
                : Row(
                    children: [
                      Icon(
                        icon,
                        size: 20,
                        color: isSelected
                            ? Colors.white
                            : AppTheme.getTextSecondaryColor(context),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.w600,
                            color: isSelected
                                ? Colors.white
                                : AppTheme.getTextPrimaryColor(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );

    if (isCollapsed) {
      return Tooltip(message: title, child: widgetTile);
    }
    return widgetTile;
  }

  Widget _buildHeader(BuildContext context, bool isMobile) {
    final patientIdText =
        _patient['patient_id']?.toString() ??
        Provider.of<AuthProvider>(context, listen: false).user?.staffUniqueId ??
        '';

    return Container(
      margin: isMobile
          ? const EdgeInsets.fromLTRB(12, 12, 12, 4)
          : const EdgeInsets.fromLTRB(16, 16, 16, 4),
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 14 : 20,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.getBorderColor(context)),
      ),
      child: Row(
        children: [
          if (isMobile) ...[
            IconButton(
              icon: const Icon(Icons.menu_rounded),
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _pageTitle,
                  style: TextStyle(
                    fontSize: isMobile ? 17 : 20,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.getTextPrimaryColor(context),
                  ),
                ),
                if (patientIdText.isNotEmpty)
                  Text(
                    'SPMC Patient Portal • ID: $patientIdText',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.getTextSecondaryColor(context),
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Refresh Data',
            onPressed: _isLoading ? null : _loadPortalData,
            icon: const Icon(
              Icons.refresh_rounded,
              color: AppTheme.primaryColor,
            ),
          ),
          NotificationBellButton(
            notifications: _notifications,
            subtitle: 'Wallet rewards, appointments & hospital updates',
            onNotificationsUpdated: (list) {
              if (mounted) {
                setState(() => _notifications = list);
              }
            },
            onNotificationTap: (n) {
              final type = (n['type'] ?? '').toString().toUpperCase();
              if (type == 'WALLET_REWARD') {
                _changePage(6);
              } else if (type == 'PRESCRIPTION_GENERATED') {
                _changePage(2);
              } else if (type.startsWith('LAB_')) {
                _changePage(3);
              } else if (type.startsWith('APPOINTMENT') ||
                  type.startsWith('CONSULTATION') ||
                  type == 'DOCTOR_CALLED') {
                _changePage(1);
              }
            },
          ),
          const AppTopBarActions(
            showClock: false,
            showSettings: false,
            showLanguageToggle: false,
          ),
          if (!isMobile) ...[const SizedBox(width: 10), const LiveClock()],
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 440),
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppTheme.getCardColor(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.getBorderColor(context)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 48,
              color: AppTheme.dangerColor,
            ),
            const SizedBox(height: 12),
            const Text(
              'Unable to load portal data',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? 'Please check your connection and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.getTextSecondaryColor(context),
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _loadPortalData,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
              style: AppTheme.primaryButton,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainContent(bool isMobile) {
    final Widget tabContent;
    switch (_selectedIndex) {
      case 0:
        tabContent = _buildOverviewTab(isMobile);
        break;
      case 1:
        tabContent = _buildAppointmentsTab(isMobile);
        break;
      case 2:
        tabContent = _buildPrescriptionsTab(isMobile);
        break;
      case 3:
        tabContent = _buildReportsTab(isMobile);
        break;
      case 4:
        tabContent = _buildProfileTab(isMobile);
        break;
      case 6:
        tabContent = _buildMyWalletTab(isMobile);
        break;
      default:
        tabContent = _buildOverviewTab(isMobile);
    }
    return KeyedSubtree(
      key: ValueKey('patient_tab_$_selectedIndex'),
      child: tabContent,
    );
  }

  // ===========================================================================
  // TAB 0: OVERVIEW
  // ===========================================================================
  Widget _buildOverviewTab(bool isMobile) {
    final name = _patient['name']?.toString() ?? 'Patient';
    final displayId = _patient['patient_id']?.toString() ?? '--';
    final age = _patient['age']?.toString() ?? '';
    final gender = _patient['gender']?.toString() ?? '';
    final bloodGroup = _patient['blood_group']?.toString() ?? '';

    final upcomingAppts = _appointments.where(_isUpcomingAppointment).toList();
    final nextAppt = upcomingAppts.isNotEmpty ? upcomingAppts.last : null;
    final latestRx = _prescriptions.isNotEmpty ? _prescriptions.first : null;
    final completedLabReports = _labReports
        .where((r) => r['status'] == 'Completed')
        .toList();
    final latestReport = completedLabReports.isNotEmpty
        ? completedLabReports.first
        : (_labReports.isNotEmpty ? _labReports.first : null);

    final upcomingCount =
        '${_stats['upcoming_appointments'] ?? upcomingAppts.length}';
    final totalApptCount =
        '${_stats['total_appointments'] ?? _appointments.length}';
    final rxCount = '${_stats['total_prescriptions'] ?? _prescriptions.length}';
    final completedReportsCount =
        '${(_stats['completed_reports'] ?? completedLabReports.length) + _documents.length + _dischargeSummaries.length}';

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Welcome & Vitals Hero Banner
          Container(
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0A4D68), Color(0xFF065A82)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0A4D68).withValues(alpha: 0.22),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -45,
                  top: -55,
                  child: IgnorePointer(
                    child: Container(
                      width: 210,
                      height: 210,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(isMobile ? 18 : 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isMobile) ...[
                        Row(
                          children: [
                            _heroInitialAvatar(name, size: 46),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Welcome, $name',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      _heroPill('ID $displayId'),
                                      if (age.isNotEmpty || gender.isNotEmpty)
                                        _heroPill(
                                          [
                                            if (age.isNotEmpty) '$age yrs',
                                            if (gender.isNotEmpty) gender,
                                          ].join(' • '),
                                        ),
                                      if (bloodGroup.isNotEmpty)
                                        _heroPill('Blood: $bloodGroup'),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (_activeAdmission != null) ...[
                          const SizedBox(height: 14),
                          _buildActiveIpdBadge(fullWidth: true),
                        ],
                      ] else
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            _heroInitialAvatar(name, size: 50),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Welcome, $name',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 23,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      _heroPill('ID $displayId'),
                                      if (age.isNotEmpty || gender.isNotEmpty)
                                        _heroPill(
                                          [
                                            if (age.isNotEmpty) '$age yrs',
                                            if (gender.isNotEmpty) gender,
                                          ].join(' • '),
                                        ),
                                      if (bloodGroup.isNotEmpty)
                                        _heroPill('Blood: $bloodGroup'),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            if (_activeAdmission != null) ...[
                              const SizedBox(width: 16),
                              _buildActiveIpdBadge(),
                            ],
                          ],
                        ),
                      if (_hasVitals(_patient)) ...[
                        const SizedBox(height: 18),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final vitalCards = <Widget>[
                              if (_patient['bp_systolic'] != null &&
                                  _patient['bp_diastolic'] != null)
                                _vitalCard(
                                  'Blood pressure',
                                  '${_patient['bp_systolic']}/${_patient['bp_diastolic']}',
                                  'mmHg',
                                ),
                              if (_patient['temp'] != null)
                                _vitalCard(
                                  'Temperature',
                                  '${_patient['temp']}',
                                  'Â°F',
                                ),
                              if (_patient['sugar'] != null)
                                _vitalCard(
                                  'Blood sugar',
                                  '${_patient['sugar']}',
                                  'mg/dL',
                                ),
                              if (_patient['weight'] != null)
                                _vitalCard(
                                  'Weight',
                                  '${_patient['weight']}',
                                  'kg',
                                ),
                            ];
                            final cols = constraints.maxWidth > 680
                                ? vitalCards.length.clamp(1, 4)
                                : constraints.maxWidth > 360
                                ? 2
                                : 1;
                            const spacing = 12.0;
                            final cardWidth =
                                (constraints.maxWidth -
                                    (spacing * (cols - 1))) /
                                cols;
                            return Wrap(
                              spacing: spacing,
                              runSpacing: spacing,
                              children: vitalCards
                                  .map(
                                    (card) =>
                                        SizedBox(width: cardWidth, child: card),
                                  )
                                  .toList(),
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

          const SizedBox(height: 16),

          // Unified 4-Metric KPI Bar
          _buildOverviewKpiStrip(
            isMobile: isMobile,
            items: [
              _OverviewKpiData(
                value: upcomingCount,
                label: 'Upcoming visits',
                icon: Icons.access_time_rounded,
                color: const Color(0xFF0284C7),
                onTap: () => _changePage(1),
              ),
              _OverviewKpiData(
                value: totalApptCount,
                label: 'Total appointments',
                icon: Icons.calendar_today_outlined,
                color: AppTheme.primaryColor,
                onTap: () => _changePage(1),
              ),
              _OverviewKpiData(
                value: rxCount,
                label: 'Prescriptions',
                icon: Icons.assignment_outlined,
                color: const Color(0xFF059669),
                onTap: () => _changePage(2),
              ),
              _OverviewKpiData(
                value: completedReportsCount,
                label: 'Completed reports',
                icon: Icons.check_rounded,
                color: const Color(0xFF16A34A),
                onTap: () => _changePage(3),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // 2x2 Overview Cards Grid (Next appointment | Recent lab reports / Latest prescription | Quick actions)
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCols = constraints.maxWidth > 860;

              final nextApptCard = _buildOverviewSectionCard(
                title: 'Next appointment',
                actionLabel: 'View all',
                onAction: () => _changePage(1),
                child: nextAppt != null
                    ? _buildAppointmentCompactPreview(nextAppt)
                    : _emptyMiniState(
                        'No upcoming appointments',
                        'No upcoming appointments scheduled. Please contact the Front Desk to schedule an appointment.',
                        icon: Icons.calendar_today_outlined,
                      ),
              );

              final recentLabCard = _buildOverviewSectionCard(
                title: 'Recent lab reports',
                subtitle: 'Latest results from the lab',
                actionLabel: 'All reports',
                onAction: () => _changePage(3),
                child: latestReport != null
                    ? _buildLabReportCompactPreview(latestReport)
                    : _emptyMiniState(
                        'No lab reports yet',
                        'Your verified laboratory test results will appear here once completed.',
                        icon: Icons.science_outlined,
                      ),
              );

              final latestRxCard = _buildOverviewSectionCard(
                title: 'Latest prescription',
                subtitle: latestRx != null
                    ? 'Dr. ${latestRx['doctor_name'] ?? 'Doctor'} • ${latestRx['source'] ?? 'OPD'}'
                    : null,
                actionLabel: 'View all',
                onAction: () => _changePage(2),
                child: latestRx != null
                    ? _buildRxCompactPreview(latestRx)
                    : _emptyMiniState(
                        'No prescriptions recorded',
                        'Medications prescribed during OPD or IPD visits will appear here.',
                        icon: Icons.medication_outlined,
                      ),
              );

              final quickActionsCard = _buildQuickActionsCard();

              if (!twoCols) {
                return Column(
                  children: [
                    nextApptCard,
                    const SizedBox(height: 16),
                    recentLabCard,
                    const SizedBox(height: 16),
                    latestRxCard,
                    const SizedBox(height: 16),
                    quickActionsCard,
                  ],
                );
              }

              return Column(
                children: [
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 10, child: nextApptCard),
                        const SizedBox(width: 16),
                        Expanded(flex: 11, child: recentLabCard),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 10, child: latestRxCard),
                        const SizedBox(width: 16),
                        Expanded(flex: 11, child: quickActionsCard),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _heroInitialAvatar(String name, {double size = 48}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      alignment: Alignment.center,
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : 'P',
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.42,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildActiveIpdBadge({bool fullWidth = false}) {
    final ward = _activeAdmission!['ward_type']?.toString() ?? 'Ward';
    final bed = _activeAdmission!['bed_number']?.toString() ?? '--';
    final doc = _activeAdmission!['doctor_name']?.toString() ?? '--';

    return Container(
      width: fullWidth ? double.infinity : null,
      constraints: fullWidth
          ? null
          : const BoxConstraints(minWidth: 230, maxWidth: 300),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ACTIVE IPD ADMISSION',
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$ward • Bed $bed',
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            'Dr. $doc',
            style: TextStyle(
              color: Colors.grey.shade700,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _heroPill(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _vitalCard(String label, String value, String unit) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          RichText(
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            text: TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextSpan(
                  text: ' $unit',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _hasVitals(Map<String, dynamic> p) {
    return (p['bp_systolic'] != null && p['bp_diastolic'] != null) ||
        p['temp'] != null ||
        p['sugar'] != null ||
        p['weight'] != null;
  }

  Widget _buildOverviewKpiStrip({
    required bool isMobile,
    required List<_OverviewKpiData> items,
  }) {
    Widget buildCell(_OverviewKpiData item) {
      return InkWell(
        onTap: item.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      item.value,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.getTextPrimaryColor(context),
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.getTextSecondaryColor(context),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: item.color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(item.icon, size: 17, color: item.color),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.getBorderColor(context)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth > 760 && !isMobile) {
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int i = 0; i < items.length; i++) ...[
                    if (i > 0)
                      VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: AppTheme.getBorderColor(context),
                      ),
                    Expanded(child: buildCell(items[i])),
                  ],
                ],
              ),
            );
          }

          if (constraints.maxWidth > 420) {
            return Column(
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: buildCell(items[0])),
                      VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: AppTheme.getBorderColor(context),
                      ),
                      Expanded(child: buildCell(items[1])),
                    ],
                  ),
                ),
                Divider(
                  height: 1,
                  thickness: 1,
                  color: AppTheme.getBorderColor(context),
                ),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: buildCell(items[2])),
                      VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: AppTheme.getBorderColor(context),
                      ),
                      Expanded(child: buildCell(items[3])),
                    ],
                  ),
                ),
              ],
            );
          }

          return Column(
            children: [
              for (int i = 0; i < items.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: AppTheme.getBorderColor(context),
                  ),
                buildCell(items[i]),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildOverviewSectionCard({
    required String title,
    String? subtitle,
    required String actionLabel,
    required VoidCallback onAction,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.getBorderColor(context)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.getTextPrimaryColor(context),
                      ),
                    ),
                    if (subtitle != null && subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.getTextSecondaryColor(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              InkWell(
                onTap: onAction,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Text(
                    actionLabel,
                    style: const TextStyle(
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _emptyMiniState(String title, String msg, {required IconData icon}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _neutralSurface(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.getBorderColor(context).withValues(alpha: 0.65),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppTheme.getCardColor(context),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.getBorderColor(context)),
            ),
            child: Icon(icon, color: AppTheme.primaryColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: AppTheme.getTextPrimaryColor(context),
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  msg,
                  style: TextStyle(
                    color: AppTheme.getTextSecondaryColor(context),
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppointmentCompactPreview(Map<String, dynamic> a) {
    final dateStr = _formatDate(a['appointment_date']);
    final timeStr = a['appointment_time']?.toString() ?? '--';
    final doc = a['doctor_name']?.toString() ?? 'Doctor';
    final dept = a['department']?.toString() ?? 'General';
    final status = a['status']?.toString() ?? 'Confirmed';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _neutralSurface(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.getBorderColor(context).withValues(alpha: 0.65),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.calendar_today_outlined,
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
                    Expanded(
                      child: Text(
                        'Dr. $doc',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14.5,
                          color: AppTheme.getTextPrimaryColor(context),
                        ),
                      ),
                    ),
                    _statusChip(status),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '$dept • $dateStr at $timeStr',
                  style: TextStyle(
                    color: AppTheme.getTextSecondaryColor(context),
                    fontSize: 12.5,
                  ),
                ),
                if (a['token_number'] != null) ...[
                  const SizedBox(height: 5),
                  Text(
                    'Token #${a['token_number']}',
                    style: const TextStyle(
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRxCompactPreview(Map<String, dynamic> rx) {
    final items = (rx['items'] as List? ?? []);
    final doc = rx['doctor_name']?.toString() ?? 'Doctor';
    final diagnosis = rx['diagnosis']?.toString() ?? '';
    final source = rx['source']?.toString() ?? 'OPD';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.getBorderColor(context).withValues(alpha: 0.8),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Dr. $doc • $source',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14.5,
                    color: AppTheme.getTextPrimaryColor(context),
                  ),
                ),
              ),
              _statusChip(rx['pharmacy_status']?.toString() ?? 'Pending'),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            '${_formatDate(rx['prescribed_date'])} • ${items.length} medicine(s)${diagnosis.isNotEmpty ? ' • $diagnosis' : ''}',
            style: TextStyle(
              color: AppTheme.getTextSecondaryColor(context),
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: items.take(3).map((m) {
                final med = m is Map ? m : <String, dynamic>{};
                final label = '${med['name'] ?? ''} ${med['dosage'] ?? ''}'
                    .trim();
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    label.isNotEmpty ? label : 'Medicine',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  String _labShortCode(String testName) {
    final parenMatch = RegExp(r'\(([A-Za-z0-9]{2,5})\)').firstMatch(testName);
    if (parenMatch != null) return parenMatch.group(1)!.toUpperCase();
    final words = testName
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.length >= 2) {
      return words.take(3).map((w) => w[0].toUpperCase()).join();
    }
    final clean = testName.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    if (clean.length >= 3) return clean.substring(0, 3).toUpperCase();
    return clean.isEmpty ? 'LAB' : clean.toUpperCase();
  }

  Widget _buildLabReportCompactPreview(Map<String, dynamic> r) {
    final testName = r['test_name']?.toString() ?? 'Lab Test';
    final doc = r['doctor_name']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: AppTheme.getCardColor(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.getBorderColor(context)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  _labShortCode(testName),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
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
                      testName,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: AppTheme.getTextPrimaryColor(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Ordered ${_formatDate(r['created_at'])}${doc.isNotEmpty ? ' • Dr. $doc' : ''}',
                      style: TextStyle(
                        color: AppTheme.getTextSecondaryColor(context),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: () {
                  final effectivePdfUrl = _resolveLabReportUrl(r);
                  if (effectivePdfUrl.isNotEmpty) {
                    showDocumentViewer(
                      context,
                      effectivePdfUrl,
                      '$testName Report',
                      fileName: _extractLabFileName(effectivePdfUrl, r),
                    );
                  } else {
                    _changePage(3);
                  }
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.primaryColor,
                  side: BorderSide(color: AppTheme.getBorderColor(context)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  minimumSize: const Size(0, 34),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  'Open',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Showing the most recent report. Older reports are under All reports.',
          style: TextStyle(
            fontSize: 11.5,
            color: AppTheme.getTextSecondaryColor(context),
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActionsCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.getBorderColor(context)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Quick actions',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppTheme.getTextPrimaryColor(context),
            ),
          ),
          const SizedBox(height: 14),
          _buildQuickActionTile(
            icon: Icons.assignment_outlined,
            title: 'Prescriptions',
            subtitle: 'View and track your medicines',
            onTap: () => _changePage(2),
          ),
          const SizedBox(height: 10),
          _buildQuickActionTile(
            icon: Icons.check_rounded,
            title: 'Lab reports',
            subtitle: 'Download completed results',
            onTap: () => _changePage(3),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: _neutralSurface(context),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppTheme.getBorderColor(context).withValues(alpha: 0.75),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.getTextPrimaryColor(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.getTextSecondaryColor(context),
                      ),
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

  // ===========================================================================
  // TAB 1: APPOINTMENTS
  // ===========================================================================
  bool _isUpcomingAppointment(Map<String, dynamic> a) {
    final status = (a['status'] ?? '').toString().toLowerCase();
    if (status == 'cancelled' || status == 'completed') return false;
    final dateStr = a['appointment_date']?.toString() ?? '';
    final dt = DateTime.tryParse(dateStr);
    if (dt == null) return true;
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    return !dt.isBefore(todayDate);
  }

  Future<void> _showRequestAppointmentDialog() async {
    List<Map<String, dynamic>> doctors = [];
    try {
      doctors = await _controller.fetchDoctors();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
      return;
    }
    if (!mounted) return;
    if (doctors.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No active doctors available.')),
      );
      return;
    }

    int selectedDoctorId = int.parse(doctors.first['doctor_id'].toString());
    DateTime selectedDate = DateTime.now().add(const Duration(days: 1));
    String? selectedTimeSlot;
    List<String> availableSlots = [];
    bool loadingSlots = true;
    final reasonCtrl = TextEditingController();
    bool submitting = false;

    Future<void> loadSlots(
      StateSetter setDlgState,
      int docId,
      DateTime d,
    ) async {
      setDlgState(() => loadingSlots = true);
      try {
        final res = await _controller.fetchDoctorSlots(
          docId,
          DateFormat('yyyy-MM-dd').format(d),
        );
        final list =
            (res['available_slots'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            [];
        setDlgState(() {
          availableSlots = list;
          selectedTimeSlot = list.isNotEmpty ? list.first : null;
          loadingSlots = false;
        });
      } catch (_) {
        setDlgState(() {
          availableSlots = [];
          selectedTimeSlot = null;
          loadingSlots = false;
        });
      }
    }

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          if (loadingSlots && availableSlots.isEmpty) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (loadingSlots) {
                loadSlots(setDlgState, selectedDoctorId, selectedDate);
              }
            });
          }
          final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);

          return AlertDialog(
            title: const Text('Request Appointment'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomDropdownSearch(
                      label: 'Select Doctor',
                      hint: 'Search & select doctor',
                      value: selectedDoctorId.toString(),
                      dropdownMap: {
                        for (final d in doctors)
                          d['doctor_id'].toString():
                              '${d['doctor_name']} • ${d['department'] ?? 'General'}',
                      },
                      height: 52,
                      borderColor: Colors.grey.shade300,
                      focusedBorderColor: Colors.blue.shade700,
                      fillColor: Colors.grey.shade50,
                      popupBgColor: Colors.white,
                      onChanged: (v) {
                        final parsed = int.tryParse(v ?? '');
                        if (parsed != null) {
                          setDlgState(() => selectedDoctorId = parsed);
                          loadSlots(setDlgState, parsed, selectedDate);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Date: $dateStr',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: selectedDate,
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(
                                const Duration(days: 60),
                              ),
                            );
                            if (picked != null) {
                              setDlgState(() => selectedDate = picked);
                              await loadSlots(
                                setDlgState,
                                selectedDoctorId,
                                picked,
                              );
                            }
                          },
                          icon: const Icon(Icons.calendar_today, size: 16),
                          label: const Text('Pick Date'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Preferred Time Slot:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (loadingSlots)
                      const LinearProgressIndicator()
                    else if (availableSlots.isEmpty)
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'No pre-listed slots. Pick a preferred time:',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.orange,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () async {
                              final t = await showTimePicker(
                                context: ctx,
                                initialTime: const TimeOfDay(
                                  hour: 10,
                                  minute: 0,
                                ),
                              );
                              if (t != null) {
                                final hh = t.hour.toString().padLeft(2, '0');
                                final mm = t.minute.toString().padLeft(2, '0');
                                setDlgState(() => selectedTimeSlot = '$hh:$mm');
                              }
                            },
                            child: Text(selectedTimeSlot ?? 'Choose Time'),
                          ),
                        ],
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: availableSlots.take(16).map((slot) {
                          return ChoiceChip(
                            label: Text(slot),
                            selected: selectedTimeSlot == slot,
                            onSelected: (_) =>
                                setDlgState(() => selectedTimeSlot = slot),
                          );
                        }).toList(),
                      ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: reasonCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Reason for visit (optional)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: submitting ? null : () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: submitting || selectedTimeSlot == null
                    ? null
                    : () async {
                        setDlgState(() => submitting = true);
                        try {
                          await _controller.requestAppointment(
                            doctorId: selectedDoctorId,
                            appointmentDate: dateStr,
                            appointmentTime: selectedTimeSlot!,
                            reasonForVisit: reasonCtrl.text,
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                          await _loadPortalData();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Appointment request submitted (Pending Nurse Review).',
                                ),
                                backgroundColor: Colors.green,
                              ),
                            );
                          }
                        } catch (e) {
                          setDlgState(() => submitting = false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  e.toString().replaceAll('Exception: ', ''),
                                ),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        }
                      },
                child: const Text('Submit Request'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _selectAlternativeSlot(
    int appointmentId,
    String date,
    String time,
  ) async {
    try {
      await _controller.selectSuggestedSlot(
        appointmentId: appointmentId,
        date: date,
        time: time,
      );
      await _loadPortalData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Slot ($date at $time) submitted for final Nurse confirmation.',
            ),
            backgroundColor: Colors.indigo,
          ),
        );
      }
    } catch (e) {
      await _loadPortalData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildAppointmentsTab(bool isMobile) {
    final upcomingCount = _appointments.where(_isUpcomingAppointment).length;
    final completedCount = _appointments
        .where(
          (a) => (a['status'] ?? '').toString().toLowerCase() == 'completed',
        )
        .length;
    final cancelledCount = _appointments
        .where(
          (a) => (a['status'] ?? '').toString().toLowerCase() == 'cancelled',
        )
        .length;

    final filtered = _appointments.where((a) {
      final status = (a['status'] ?? '').toString();
      if (_apptFilter == 'Upcoming' && !_isUpcomingAppointment(a)) return false;
      if (_apptFilter == 'Completed' && status.toLowerCase() != 'completed')
        return false;
      if (_apptFilter == 'Cancelled' && status.toLowerCase() != 'cancelled')
        return false;

      if (_apptSearch.trim().isNotEmpty) {
        final q = _apptSearch.trim().toLowerCase();
        final doc = (a['doctor_name'] ?? '').toString().toLowerCase();
        final dept = (a['department'] ?? '').toString().toLowerCase();
        final reason = (a['reason_for_visit'] ?? '').toString().toLowerCase();
        final diag = (a['diagnosis'] ?? '').toString().toLowerCase();
        if (!doc.contains(q) &&
            !dept.contains(q) &&
            !reason.contains(q) &&
            !diag.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    String apptKey(Map<String, dynamic> a) =>
        a['id']?.toString() ??
        '${a['appointment_date']}_${a['appointment_time']}_${a['doctor_name']}';

    Map<String, dynamic>? selectedAppt;
    if (filtered.isNotEmpty) {
      selectedAppt = filtered.firstWhere(
        (a) => apptKey(a) == _selectedApptId,
        orElse: () => filtered.first,
      );
    }

    String chipLabel(String name, int count) =>
        count > 0 ? '$name ($count)' : name;

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'My Appointments',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              ElevatedButton.icon(
                onPressed: _showRequestAppointmentDialog,
                icon: const Icon(Icons.add_circle_outline, size: 16),
                label: const Text('Request Appointment'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildFilterToolbar(
            isMobile: isMobile,
            searchHint: 'Search doctor or diagnosis...',
            onSearchChanged: (v) => setState(() => _apptSearch = v),
            filters: [
              MapEntry('All', 'All (${_appointments.length})'),
              MapEntry('Upcoming', chipLabel('Upcoming', upcomingCount)),
              MapEntry('Completed', chipLabel('Completed', completedCount)),
              MapEntry('Cancelled', chipLabel('Cancelled', cancelledCount)),
            ],
            selectedFilter: _apptFilter,
            onFilterSelected: (f) => setState(() => _apptFilter = f),
          ),
          const SizedBox(height: 18),
          if (filtered.isEmpty)
            _buildEmptyTabCard(
              Icons.event_busy_rounded,
              'No appointments found',
              'Your booked and past clinic visits will appear here.',
            )
          else if (isMobile) ...[
            ...filtered.map(
              (a) => _buildAppointmentCard(
                a,
                isMobile: true,
                isSelected:
                    selectedAppt != null && apptKey(a) == apptKey(selectedAppt),
                onTap: () => setState(() => _selectedApptId = apptKey(a)),
              ),
            ),
            if (selectedAppt != null) ...[
              const SizedBox(height: 6),
              _buildAppointmentSummaryInspector(selectedAppt),
            ],
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    children: filtered
                        .map(
                          (a) => _buildAppointmentCard(
                            a,
                            isSelected:
                                selectedAppt != null &&
                                apptKey(a) == apptKey(selectedAppt),
                            onTap: () =>
                                setState(() => _selectedApptId = apptKey(a)),
                          ),
                        )
                        .toList(),
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  flex: 2,
                  child: selectedAppt != null
                      ? _buildAppointmentSummaryInspector(selectedAppt)
                      : const SizedBox.shrink(),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildAppointmentDateTile(dynamic rawDate, String status) {
    String dayText = '--';
    String monthText = '';
    if (rawDate != null) {
      final dt = DateTime.tryParse(rawDate.toString().trim());
      if (dt != null) {
        final local = dt.isUtc ? dt.toLocal() : dt;
        dayText = DateFormat('dd').format(local);
        monthText = DateFormat('MMM').format(local).toUpperCase();
      }
    }

    final lower = status.toLowerCase();
    final Color bgColor;
    final Color textColor;
    if (lower == 'waiting' || lower == 'pending') {
      bgColor = const Color(0xFFD97706).withValues(alpha: 0.12);
      textColor = const Color(0xFFB45309);
    } else if (lower == 'cancelled') {
      bgColor = AppTheme.dangerColor.withValues(alpha: 0.10);
      textColor = AppTheme.dangerColor;
    } else {
      bgColor = _neutralSurface(context);
      textColor = AppTheme.getTextPrimaryColor(context);
    }

    return Container(
      width: 52,
      height: 54,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppTheme.getBorderColor(context).withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            dayText,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              height: 1.1,
              color: textColor,
            ),
          ),
          if (monthText.isNotEmpty)
            Text(
              monthText,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
                color:
                    lower == 'waiting' ||
                        lower == 'pending' ||
                        lower == 'cancelled'
                    ? textColor
                    : AppTheme.getTextSecondaryColor(context),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAppointmentCard(
    Map<String, dynamic> a, {
    required bool isSelected,
    required VoidCallback onTap,
    bool isMobile = false,
  }) {
    final status = a['status']?.toString() ?? 'Confirmed';
    final doc = a['doctor_name']?.toString() ?? 'Doctor';
    final dept = a['department']?.toString() ?? 'General';
    final timeStr = a['appointment_time']?.toString() ?? '--';
    final token = a['token_number'];
    final isRewardsConsultation =
        a['is_rewards_consultation'] == true ||
        a['is_rewards_consultation'] == 'true';
    final rewardsType = a['rewards_consultation_type']?.toString() ?? '';
    final rewardsCoins = a['rewards_coins_redeemed']?.toString() ?? '0';
    final rewardsStatus = a['rewards_redemption_status']?.toString() ?? '';
    final apptType =
        a['appointment_type']?.toString() ??
        a['triage_priority']?.toString() ??
        'Routine';
    final apptTypeLabel = isRewardsConsultation
        ? 'Rewards Consultation – Free'
              '${rewardsType.isEmpty ? '' : ' • $rewardsType'}'
        : apptType;
    final paymentStatus = a['payment_status']?.toString() ?? 'Unpaid';
    final reason = a['reason_for_visit']?.toString().trim() ?? '';
    final diagnosis = a['diagnosis']?.toString().trim() ?? '';
    final cancellationReason =
        a['cancellation_reason']?.toString().trim() ?? '';

    final String summaryLine;
    Color summaryColor = AppTheme.getTextSecondaryColor(context);
    if (status.toLowerCase() == 'cancelled' && cancellationReason.isNotEmpty) {
      summaryLine = 'Cancelled: $cancellationReason';
      summaryColor = AppTheme.dangerColor;
    } else if (diagnosis.isNotEmpty) {
      summaryLine = diagnosis;
      summaryColor = AppTheme.getTextPrimaryColor(context);
    } else if (reason.isNotEmpty) {
      summaryLine = 'Reason: $reason';
    } else {
      summaryLine = 'Consultation visit';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected
              ? AppTheme.primaryColor
              : AppTheme.getBorderColor(context),
          width: isSelected ? 1.6 : 1,
        ),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: AppTheme.primaryColor.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 14 : 16,
              vertical: isMobile ? 12 : 14,
            ),
            child: isMobile
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _buildAppointmentDateTile(
                            a['appointment_date'],
                            status,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Dr. $doc',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.getTextPrimaryColor(
                                      context,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  dept,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: AppTheme.getTextSecondaryColor(
                                      context,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          _statusChip(status),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: AppTheme.getBorderColor(
                          context,
                        ).withValues(alpha: 0.65),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              '$timeStr${token != null ? ' • Token #$token' : ''} • $apptTypeLabel',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.getTextSecondaryColor(context),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _statusChip(paymentStatus, subtle: true),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        summaryLine,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          fontWeight: diagnosis.isNotEmpty
                              ? FontWeight.w500
                              : FontWeight.normal,
                          color: summaryColor,
                        ),
                      ),
                      if (isRewardsConsultation) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Rewards redemption: $rewardsCoins coins'
                          '${rewardsType.isEmpty ? '' : ' • $rewardsType'}'
                          '${rewardsStatus.isEmpty ? '' : ' • $rewardsStatus'}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.green.shade800,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _buildAppointmentDateTile(a['appointment_date'], status),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Dr. $doc • $dept',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.getTextPrimaryColor(context),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '$timeStr${token != null ? ' • Token #$token' : ''} • $apptTypeLabel',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.getTextSecondaryColor(context),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              summaryLine,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: diagnosis.isNotEmpty
                                    ? FontWeight.w500
                                    : FontWeight.normal,
                                color: summaryColor,
                              ),
                            ),
                            if (isRewardsConsultation) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Rewards redemption: $rewardsCoins coins'
                                '${rewardsType.isEmpty ? '' : ' • $rewardsType'}'
                                '${rewardsStatus.isEmpty ? '' : ' • $rewardsStatus'}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.green.shade800,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _statusChip(status),
                          const SizedBox(height: 5),
                          _statusChip(paymentStatus, subtle: true),
                        ],
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildAppointmentSummaryInspector(Map<String, dynamic> a) {
    final doc = a['doctor_name']?.toString() ?? 'Doctor';
    final department = a['department']?.toString() ?? 'General';
    final dateStr = _formatDate(a['appointment_date']);
    final timeStr = a['appointment_time']?.toString() ?? '--';
    final token = a['token_number'];
    final isRewardsConsultation =
        a['is_rewards_consultation'] == true ||
        a['is_rewards_consultation'] == 'true';
    final rewardsType = a['rewards_consultation_type']?.toString() ?? '';
    final rewardsCoins = a['rewards_coins_redeemed']?.toString() ?? '0';
    final rewardsStatus = a['rewards_redemption_status']?.toString() ?? '';
    final diagnosis = a['diagnosis']?.toString().trim() ?? '';
    final reason = a['reason_for_visit']?.toString().trim() ?? '';
    final plan = a['plan']?.toString().trim() ?? '';
    final cancellationReason =
        a['cancellation_reason']?.toString().trim() ?? '';

    final bpText =
        (a['blood_pressure_systolic'] != null &&
            a['blood_pressure_diastolic'] != null)
        ? '${a['blood_pressure_systolic']}/${a['blood_pressure_diastolic']} mmHg'
        : '--';
    final pulseText = a['pulse'] != null ? '${a['pulse']} bpm' : '--';
    final tempText = a['temperature'] != null
        ? '${a['temperature']} Â°F'
        : '--';
    final spo2Text = a['spo2'] != null ? '${a['spo2']} %' : '--';

    final String notesBody;
    if (plan.isNotEmpty) {
      notesBody = plan;
    } else if (cancellationReason.isNotEmpty) {
      notesBody = 'Cancellation Reason: $cancellationReason';
    } else if (reason.isNotEmpty && diagnosis.isNotEmpty) {
      notesBody = reason;
    } else {
      notesBody = 'No clinical notes recorded for this visit.';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.getBorderColor(context)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'VISIT SUMMARY',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: AppTheme.primaryColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Dr. $doc • $department',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.getTextPrimaryColor(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '$dateStr • $timeStr${token != null ? ' • Token #$token' : ''}',
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.getTextSecondaryColor(context),
            ),
          ),
          if (isRewardsConsultation) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Rewards Consultation – Free'
                '${rewardsType.isEmpty ? '' : ' • $rewardsType'}'
                ' • $rewardsCoins coins ${rewardsStatus.toUpperCase() == 'RESERVED' ? 'reserved' : 'redeemed'}'
                '${rewardsStatus.isEmpty ? '' : ' • $rewardsStatus'}'
                ' • Fee: ₹0',
                style: TextStyle(
                  color: Colors.green.shade800,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if ((a['status'] ?? '').toString() == 'Pending Nurse Review') ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.shade200),
              ),
              child: Text(
                'Pending Nurse Review — Your requested slot is awaiting nurse confirmation.',
                style: TextStyle(
                  color: Colors.amber.shade900,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ),
          ],
          if ((a['status'] ?? '').toString() ==
              'Awaiting Patient Selection') ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.indigo.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.indigo.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Awaiting Patient Selection',
                    style: TextStyle(
                      color: Colors.indigo.shade900,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Your requested slot was unavailable. Please select one of the suggested alternative slots:',
                    style: TextStyle(
                      color: Colors.indigo.shade800,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if ((a['suggested_slots'] as List? ?? []).isEmpty)
                    const Text(
                      'No alternative slots available. Please contact the clinic.',
                      style: TextStyle(fontSize: 12, color: Colors.red),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: (a['suggested_slots'] as List).map((s) {
                        final slotMap = Map<String, dynamic>.from(s as Map);
                        final sDate = '${slotMap['date'] ?? ''}';
                        final sTime = '${slotMap['time'] ?? ''}';
                        return ElevatedButton.icon(
                          onPressed: () => _selectAlternativeSlot(
                            int.parse(a['id'].toString()),
                            sDate,
                            sTime,
                          ),
                          icon: const Icon(Icons.event_available, size: 15),
                          label: Text('$sDate • $sTime'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.indigo.shade600,
                            foregroundColor: Colors.white,
                          ),
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
          ],
          Divider(height: 24, color: AppTheme.getBorderColor(context)),
          Text(
            'Diagnosis / Reason',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.getTextSecondaryColor(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            diagnosis.isNotEmpty
                ? diagnosis
                : (reason.isNotEmpty ? reason : 'General Consultation'),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.getTextPrimaryColor(context),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _buildVitalSummaryBox('Blood Pressure', bpText)),
              const SizedBox(width: 10),
              Expanded(child: _buildVitalSummaryBox('Pulse Rate', pulseText)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _buildVitalSummaryBox('Temperature', tempText)),
              const SizedBox(width: 10),
              Expanded(child: _buildVitalSummaryBox('SpO₂', spo2Text)),
            ],
          ),
          if (a['sugar_level'] != null) ...[
            const SizedBox(height: 10),
            _buildVitalSummaryBox(
              'Blood Sugar',
              '${a['sugar_level']} mg/dL',
              fullWidth: true,
            ),
          ],
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _neutralSurface(context),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppTheme.getBorderColor(context).withValues(alpha: 0.6),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Clinical Notes',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.getTextSecondaryColor(context),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  notesBody,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: AppTheme.getTextPrimaryColor(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVitalSummaryBox(
    String label,
    String value, {
    bool fullWidth = false,
  }) {
    return Container(
      width: fullWidth ? double.infinity : null,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: _neutralSurface(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppTheme.getBorderColor(context).withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: AppTheme.getTextSecondaryColor(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppTheme.getTextPrimaryColor(context),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // TAB 2: PRESCRIPTIONS
  // ===========================================================================
  List<Map<String, dynamic>> _flattenPrescriptionEntries() {
    final entries = <Map<String, dynamic>>[];
    for (final rx in _prescriptions) {
      final rawItems = (rx['items'] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final source = rx['source']?.toString() ?? 'OPD';
      final rxId =
          rx['id']?.toString() ??
          '${rx['prescribed_date']}_${rx['doctor_name']}';
      if (rawItems.isEmpty) {
        entries.add({
          'entry_key': '$rxId-0',
          'source': source,
          'prescribed_date': rx['prescribed_date'],
          'doctor_name': rx['doctor_name'] ?? 'Doctor',
          'department': rx['department'] ?? '',
          'diagnosis': rx['diagnosis'] ?? '',
          'notes': rx['notes'] ?? '',
          'plan': rx['plan'] ?? '',
          'pharmacy_status': rx['pharmacy_status'] ?? 'Pending',
          'invoice_number': rx['invoice_number'],
          'invoice_payment_status': rx['invoice_payment_status'],
          'name': 'Prescribed Medication',
          'dosage': '',
          'frequency': '',
          'duration': '',
          'route': '',
          'instructions': '',
        });
      } else {
        for (int i = 0; i < rawItems.length; i++) {
          final item = rawItems[i];
          entries.add({
            'entry_key': '$rxId-$i',
            'source': source,
            'prescribed_date': rx['prescribed_date'],
            'doctor_name': rx['doctor_name'] ?? 'Doctor',
            'department': rx['department'] ?? '',
            'diagnosis': rx['diagnosis'] ?? '',
            'notes': rx['notes'] ?? '',
            'plan': rx['plan'] ?? '',
            'pharmacy_status': rx['pharmacy_status'] ?? 'Pending',
            'invoice_number': rx['invoice_number'],
            'invoice_payment_status': rx['invoice_payment_status'],
            'name': item['name']?.toString().trim().isNotEmpty == true
                ? item['name'].toString()
                : 'Medicine',
            'dosage': item['dosage']?.toString() ?? '',
            'frequency': item['frequency']?.toString() ?? '',
            'duration': item['duration']?.toString() ?? '',
            'route': item['route']?.toString() ?? '',
            'instructions': item['instructions']?.toString() ?? '',
          });
        }
      }
    }
    return entries;
  }

  Widget _buildPrescriptionsTab(bool isMobile) {
    final allEntries = _flattenPrescriptionEntries();
    final opdCount = allEntries.where((e) => e['source'] == 'OPD').length;
    final ipdCount = allEntries.where((e) => e['source'] == 'IPD').length;
    final pendingCount = allEntries
        .where(
          (e) =>
              (e['pharmacy_status'] ?? '').toString().toLowerCase() !=
              'dispensed',
        )
        .length;

    final unpaidEntry = allEntries.cast<Map<String, dynamic>?>().firstWhere(
      (e) =>
          e != null &&
          e['invoice_number'] != null &&
          e['invoice_number'].toString().isNotEmpty &&
          (e['invoice_payment_status'] ?? 'Unpaid').toString().toLowerCase() !=
              'paid',
      orElse: () => null,
    );
    final latestInvoiceEntry =
        unpaidEntry ??
        allEntries.cast<Map<String, dynamic>?>().firstWhere(
          (e) =>
              e != null &&
              e['invoice_number'] != null &&
              e['invoice_number'].toString().isNotEmpty,
          orElse: () => null,
        );

    final filtered = allEntries.where((entry) {
      final src = (entry['source'] ?? 'OPD').toString();
      if (_rxFilter != 'All' && src != _rxFilter) return false;
      if (_rxSearch.trim().isNotEmpty) {
        final q = _rxSearch.trim().toLowerCase();
        final med = (entry['name'] ?? '').toString().toLowerCase();
        final doc = (entry['doctor_name'] ?? '').toString().toLowerCase();
        final dept = (entry['department'] ?? '').toString().toLowerCase();
        final diag = (entry['diagnosis'] ?? '').toString().toLowerCase();
        if (!med.contains(q) &&
            !doc.contains(q) &&
            !dept.contains(q) &&
            !diag.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    Map<String, dynamic>? selectedEntry;
    if (filtered.isNotEmpty) {
      selectedEntry = filtered.firstWhere(
        (e) => e['entry_key'] == _selectedRxItemKey,
        orElse: () => filtered.first,
      );
    }

    final kpiCards = [
      _buildRxTopKpiCard(
        title: 'Total Prescriptions',
        value: '${allEntries.length}',
        icon: Icons.assignment_outlined,
        iconColor: AppTheme.primaryColor,
      ),
      _buildRxTopKpiCard(
        title: 'Pending Dispense',
        value: '$pendingCount',
        icon: Icons.hourglass_bottom_rounded,
        iconColor: const Color(0xFFD97706),
      ),
      _buildRxBillKpiCard(
        title: unpaidEntry != null
            ? 'Unpaid Pharmacy Bill'
            : 'Pharmacy Billing',
        invoiceNumber: latestInvoiceEntry?['invoice_number']?.toString(),
        statusText: latestInvoiceEntry == null
            ? 'No Bills'
            : (latestInvoiceEntry['invoice_payment_status']?.toString() ??
                  'Unpaid'),
      ),
    ];

    Widget buildCardsGrid() {
      if (isMobile) {
        return Column(
          children: filtered
              .map(
                (entry) => _buildPrescriptionGridCard(
                  entry,
                  isSelected:
                      selectedEntry != null &&
                      entry['entry_key'] == selectedEntry['entry_key'],
                  onTap: () => setState(
                    () => _selectedRxItemKey = entry['entry_key']?.toString(),
                  ),
                ),
              )
              .toList(),
        );
      }

      final rows = <Widget>[];
      for (int i = 0; i < filtered.length; i += 2) {
        final first = filtered[i];
        final second = i + 1 < filtered.length ? filtered[i + 1] : null;
        rows.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _buildPrescriptionGridCard(
                      first,
                      marginBottom: 0,
                      isSelected:
                          selectedEntry != null &&
                          first['entry_key'] == selectedEntry['entry_key'],
                      onTap: () => setState(
                        () =>
                            _selectedRxItemKey = first['entry_key']?.toString(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: second != null
                        ? _buildPrescriptionGridCard(
                            second,
                            marginBottom: 0,
                            isSelected:
                                selectedEntry != null &&
                                second['entry_key'] ==
                                    selectedEntry['entry_key'],
                            onTap: () => setState(
                              () => _selectedRxItemKey = second['entry_key']
                                  ?.toString(),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      return Column(children: rows);
    }

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isMobile)
            Column(
              children: [
                kpiCards[0],
                const SizedBox(height: 10),
                kpiCards[1],
                const SizedBox(height: 10),
                kpiCards[2],
              ],
            )
          else
            Row(
              children: [
                Expanded(child: kpiCards[0]),
                const SizedBox(width: 14),
                Expanded(child: kpiCards[1]),
                const SizedBox(width: 14),
                Expanded(child: kpiCards[2]),
              ],
            ),
          const SizedBox(height: 18),
          _buildFilterToolbar(
            isMobile: isMobile,
            searchHint: 'Search medicine or doctor...',
            onSearchChanged: (v) => setState(() => _rxSearch = v),
            filters: [
              MapEntry('All', 'All (${allEntries.length})'),
              MapEntry('OPD', 'OPD ($opdCount)'),
              MapEntry('IPD', 'IPD ($ipdCount)'),
            ],
            selectedFilter: _rxFilter,
            onFilterSelected: (f) => setState(() => _rxFilter = f),
          ),
          const SizedBox(height: 18),
          if (filtered.isEmpty)
            _buildEmptyTabCard(
              Icons.medication_outlined,
              'No prescriptions found',
              'Doctor-prescribed outpatient and inpatient medications will appear here.',
            )
          else if (isMobile) ...[
            buildCardsGrid(),
            if (selectedEntry != null) ...[
              const SizedBox(height: 4),
              _buildDosageScheduleInspector(selectedEntry),
            ],
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 2, child: buildCardsGrid()),
                const SizedBox(width: 18),
                Expanded(
                  flex: 1,
                  child: selectedEntry != null
                      ? _buildDosageScheduleInspector(selectedEntry)
                      : const SizedBox.shrink(),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildRxTopKpiCard({
    required String title,
    required String value,
    required IconData icon,
    required Color iconColor,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 78),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.getBorderColor(context)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.getTextSecondaryColor(context),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.getTextPrimaryColor(context),
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
        ],
      ),
    );
  }

  Widget _buildRxBillKpiCard({
    required String title,
    required String? invoiceNumber,
    required String statusText,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 78),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.getBorderColor(context)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.getTextSecondaryColor(context),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  invoiceNumber ?? 'No Unpaid Bills',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: invoiceNumber != null ? 16 : 15,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.getTextPrimaryColor(context),
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _statusChip(statusText, subtle: true),
        ],
      ),
    );
  }

  Widget _buildPrescriptionGridCard(
    Map<String, dynamic> entry, {
    required bool isSelected,
    required VoidCallback onTap,
    double marginBottom = 12,
  }) {
    final source = entry['source']?.toString() ?? 'OPD';
    final doc = entry['doctor_name']?.toString() ?? 'Doctor';
    final dept = entry['department']?.toString().trim() ?? '';
    final diagnosis = entry['diagnosis']?.toString().trim() ?? '';
    final pharmacyStatus = entry['pharmacy_status']?.toString() ?? 'Pending';
    final dosage = entry['dosage']?.toString().trim() ?? '';
    final freq = entry['frequency']?.toString().trim() ?? '';
    final duration = entry['duration']?.toString().trim() ?? '';
    final route = entry['route']?.toString().trim() ?? '';

    final specChips = <String>[
      if (dosage.isNotEmpty) 'Dose: $dosage',
      if (freq.isNotEmpty) 'Freq: $freq',
      if (duration.isNotEmpty) duration,
      if (route.isNotEmpty) 'Route: $route',
    ];

    return Container(
      margin: EdgeInsets.only(bottom: marginBottom),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected
              ? AppTheme.primaryColor
              : AppTheme.getBorderColor(context),
          width: isSelected ? 1.5 : 1,
        ),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: AppTheme.primaryColor.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: _neutralSurface(context),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: AppTheme.getBorderColor(
                                context,
                              ).withValues(alpha: 0.7),
                            ),
                          ),
                          child: Text(
                            source,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 11,
                              color: source == 'IPD'
                                  ? AppTheme.secondaryColor
                                  : AppTheme.primaryColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _formatDate(entry['prescribed_date']),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.getTextSecondaryColor(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _statusChip(pharmacyStatus),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      entry['name']?.toString() ?? 'Medicine',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15.5,
                        color: AppTheme.getTextPrimaryColor(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      dept.isNotEmpty ? 'Dr. $doc • $dept' : 'Dr. $doc',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.getTextSecondaryColor(context),
                      ),
                    ),
                    if (diagnosis.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Dx: $diagnosis',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.getTextSecondaryColor(context),
                        ),
                      ),
                    ],
                  ],
                ),
                if (specChips.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _neutralSurface(context),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: specChips.map(_medSpecChip).toList(),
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

  List<String> _parseDailyRegimenSlots(String rawFrequency) {
    final freq = rawFrequency.trim();
    if (freq.isEmpty) return ['--', '--', '--'];

    final triplet = RegExp(
      r'(\d+)\s*[-/]\s*(\d+)\s*[-/]\s*(\d+)',
    ).firstMatch(freq);
    if (triplet != null) {
      return [triplet.group(1)!, triplet.group(2)!, triplet.group(3)!];
    }

    final upper = freq.toUpperCase();
    if (upper.contains('TDS') ||
        upper.contains('TID') ||
        upper.contains('THRICE')) {
      return ['1', '1', '1'];
    }
    if (upper.contains('BD') ||
        upper.contains('BID') ||
        upper.contains('TWICE')) {
      return ['1', '0', '1'];
    }
    if (upper == 'OD' ||
        upper.contains('ONCE DAILY') ||
        upper.contains('MORNING')) {
      return ['1', '0', '0'];
    }
    if (upper.contains('HS') ||
        upper.contains('NIGHT') ||
        upper.contains('BEDTIME')) {
      return ['0', '0', '1'];
    }
    if (upper.contains('NOON') || upper.contains('AFTERNOON')) {
      return ['0', '1', '0'];
    }
    return ['1', '0', '0'];
  }

  Widget _buildDosageScheduleInspector(Map<String, dynamic> entry) {
    final freq = entry['frequency']?.toString() ?? '';
    final slots = _parseDailyRegimenSlots(freq);
    final invNo = entry['invoice_number']?.toString();
    final payStatus = entry['invoice_payment_status']?.toString() ?? 'Unpaid';
    final source = entry['source']?.toString() ?? 'OPD';
    final pharmacyStatus = entry['pharmacy_status']?.toString() ?? 'Pending';
    final doc = entry['doctor_name']?.toString() ?? 'Doctor';
    final instructions = entry['instructions']?.toString().trim() ?? '';

    final bool isPaid = payStatus.toLowerCase() == 'paid';
    final Color billingBg = isPaid
        ? const Color(0xFF16A34A).withValues(alpha: 0.08)
        : (invNo != null
              ? const Color(0xFFD97706).withValues(alpha: 0.10)
              : _neutralSurface(context));
    final Color billingStatusColor = isPaid
        ? const Color(0xFF16A34A)
        : (invNo != null
              ? const Color(0xFFD97706)
              : AppTheme.getTextSecondaryColor(context));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.getBorderColor(context)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DAILY REGIMEN',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: AppTheme.primaryColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Dosage Schedule',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.getTextPrimaryColor(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${entry['name'] ?? 'Medicine'}${freq.isNotEmpty ? ' • $freq' : ''}',
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.getTextSecondaryColor(context),
            ),
          ),
          Divider(height: 24, color: AppTheme.getBorderColor(context)),
          Row(
            children: [
              Expanded(child: _buildRegimenSlotBox('Morning', slots[0])),
              const SizedBox(width: 8),
              Expanded(child: _buildRegimenSlotBox('Afternoon', slots[1])),
              const SizedBox(width: 8),
              Expanded(child: _buildRegimenSlotBox('Night', slots[2])),
            ],
          ),
          if (instructions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Instructions: $instructions',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.getTextSecondaryColor(context),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: billingBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: billingStatusColor.withValues(alpha: 0.22),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Pharmacy Billing',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.getTextPrimaryColor(context),
                        ),
                      ),
                    ),
                    Text(
                      invNo != null ? payStatus : pharmacyStatus,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: billingStatusColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  invNo != null ? 'Invoice: $invNo' : 'Status: $pharmacyStatus',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.getTextSecondaryColor(context),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$source $pharmacyStatus • Dr. $doc',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.getTextPrimaryColor(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRegimenSlotBox(String label, String count) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: _neutralSurface(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppTheme.getBorderColor(context).withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: AppTheme.getTextSecondaryColor(context),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            count,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.getTextPrimaryColor(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _medSpecChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.getBorderColor(context)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppTheme.getTextPrimaryColor(context),
        ),
      ),
    );
  }

  // ===========================================================================
  // TAB 3: REPORTS & DOCUMENTS
  // ===========================================================================
  List<Map<String, dynamic>> _extractLabResults(Map<String, dynamic> req) {
    final rawResults = req['result_details'];
    if (rawResults is List) {
      return rawResults
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (rawResults is String && rawResults.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawResults);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      } catch (_) {}
    }
    return <Map<String, dynamic>>[];
  }

  Widget _buildReportsTab(bool isMobile) {
    final q = _reportSearch.trim().toLowerCase();

    final filteredLabs =
        (_reportFilter == 'All' || _reportFilter == 'Lab Reports')
        ? _labReports.where((r) {
            if (q.isEmpty) return true;
            return (r['test_name'] ?? '').toString().toLowerCase().contains(
                  q,
                ) ||
                (r['doctor_name'] ?? '').toString().toLowerCase().contains(q) ||
                (r['status'] ?? '').toString().toLowerCase().contains(q);
          }).toList()
        : <Map<String, dynamic>>[];

    final filteredDocs =
        (_reportFilter == 'All' || _reportFilter == 'Documents')
        ? _documents.where((d) {
            if (q.isEmpty) return true;
            return (d['title'] ?? '').toString().toLowerCase().contains(q) ||
                (d['file_name'] ?? '').toString().toLowerCase().contains(q) ||
                (d['doctor_name'] ?? '').toString().toLowerCase().contains(q);
          }).toList()
        : <Map<String, dynamic>>[];

    final filteredDischarge =
        (_reportFilter == 'All' || _reportFilter == 'Discharge')
        ? _dischargeSummaries.where((s) {
            if (q.isEmpty) return true;
            return (s['diagnosis'] ?? '').toString().toLowerCase().contains(
                  q,
                ) ||
                (s['doctor_name'] ?? '').toString().toLowerCase().contains(q) ||
                (s['ward_type'] ?? '').toString().toLowerCase().contains(q) ||
                (s['admission_number'] ?? '').toString().toLowerCase().contains(
                  q,
                );
          }).toList()
        : <Map<String, dynamic>>[];

    final totalCount =
        _labReports.length + _documents.length + _dischargeSummaries.length;

    String labKey(Map<String, dynamic> r) => 'lab-${r['id'] ?? r['test_name']}';
    String docKey(Map<String, dynamic> d) =>
        'doc-${d['id'] ?? d['file_name'] ?? d['title']}';
    String disKey(Map<String, dynamic> s) =>
        'dis-${s['id'] ?? s['admission_number']}';

    final selectableItems = <Map<String, dynamic>>[
      ...filteredLabs.map((r) => {'kind': 'lab', 'key': labKey(r), 'data': r}),
      ...filteredDocs.map((d) => {'kind': 'doc', 'key': docKey(d), 'data': d}),
      ...filteredDischarge.map(
        (s) => {'kind': 'discharge', 'key': disKey(s), 'data': s},
      ),
    ];

    Map<String, dynamic>? selectedItem;
    if (selectableItems.isNotEmpty) {
      selectedItem = selectableItems.firstWhere(
        (item) => item['key'] == _selectedReportKey,
        orElse: () => selectableItems.first,
      );
    }

    String chipLabel(String name, int count) =>
        count > 0 ? '$name ($count)' : name;

    Widget buildLeftColumn() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (filteredLabs.isNotEmpty) ...[
            _sectionHeaderWithCount(
              'Laboratory Reports',
              '${filteredLabs.length} ${filteredLabs.length == 1 ? 'test' : 'tests'}',
            ),
            const SizedBox(height: 10),
            ...filteredLabs.map(
              (r) => _buildLabReportListCard(
                r,
                isMobile: isMobile,
                isSelected:
                    selectedItem != null && selectedItem['key'] == labKey(r),
                onTap: () => setState(() => _selectedReportKey = labKey(r)),
              ),
            ),
          ],
          if (filteredDocs.isNotEmpty) ...[
            if (filteredLabs.isNotEmpty) const SizedBox(height: 14),
            _sectionHeaderWithCount(
              'Medical Documents',
              '${filteredDocs.length} ${filteredDocs.length == 1 ? 'file' : 'files'}',
            ),
            const SizedBox(height: 10),
            ...filteredDocs.map(
              (d) => _buildDocumentListCard(
                d,
                isMobile: isMobile,
                isSelected:
                    selectedItem != null && selectedItem['key'] == docKey(d),
                onTap: () => setState(() => _selectedReportKey = docKey(d)),
              ),
            ),
          ],
          if (filteredDischarge.isNotEmpty) ...[
            if (filteredLabs.isNotEmpty || filteredDocs.isNotEmpty)
              const SizedBox(height: 14),
            _sectionHeaderWithCount(
              'IPD Discharge Summaries',
              '${filteredDischarge.length} ${filteredDischarge.length == 1 ? 'record' : 'records'}',
            ),
            const SizedBox(height: 10),
            ...filteredDischarge.map(
              (s) => _buildDischargeSummaryListCard(
                s,
                isMobile: isMobile,
                isSelected:
                    selectedItem != null && selectedItem['key'] == disKey(s),
                onTap: () => setState(() => _selectedReportKey = disKey(s)),
              ),
            ),
          ],
        ],
      );
    }

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'My Appointments',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              ElevatedButton.icon(
                onPressed: _showRequestAppointmentDialog,
                icon: const Icon(Icons.add_circle_outline, size: 16),
                label: const Text('Request Appointment'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildFilterToolbar(
            isMobile: isMobile,
            searchHint: 'Search test or doctor...',
            onSearchChanged: (v) => setState(() => _reportSearch = v),
            filters: [
              MapEntry('All', 'All ($totalCount)'),
              MapEntry(
                'Lab Reports',
                chipLabel('Lab Reports', _labReports.length),
              ),
              MapEntry('Documents', chipLabel('Documents', _documents.length)),
              MapEntry(
                'Discharge',
                chipLabel('Discharge', _dischargeSummaries.length),
              ),
            ],
            selectedFilter: _reportFilter,
            onFilterSelected: (f) => setState(() => _reportFilter = f),
          ),
          const SizedBox(height: 18),
          if (selectableItems.isEmpty)
            _buildEmptyTabCard(
              Icons.science_outlined,
              'No reports or medical documents found',
              'Your lab test results, uploaded medical files, and discharge summaries will appear here.',
            )
          else if (isMobile) ...[
            buildLeftColumn(),
            if (selectedItem != null) ...[
              const SizedBox(height: 8),
              _buildReportInspectorCard(selectedItem),
            ],
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: buildLeftColumn()),
                const SizedBox(width: 20),
                Expanded(
                  flex: 2,
                  child: selectedItem != null
                      ? _buildReportInspectorCard(selectedItem)
                      : const SizedBox.shrink(),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _sectionHeaderWithCount(String title, String countLabel) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.bold,
              color: AppTheme.getTextPrimaryColor(context),
            ),
          ),
        ),
        Text(
          countLabel,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppTheme.getTextSecondaryColor(context),
          ),
        ),
      ],
    );
  }

  /// Shared responsive card for lab reports, uploaded documents, and discharge summaries.
  Widget _buildReportListTileCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required String badgeLabel,
    required bool isSelected,
    required bool isMobile,
    required VoidCallback onTap,
  }) {
    final iconBox = Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: iconColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: iconColor, size: 19),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected
              ? AppTheme.primaryColor
              : AppTheme.getBorderColor(context),
          width: isSelected ? 1.6 : 1,
        ),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: AppTheme.primaryColor.withValues(alpha: 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 14,
              vertical: isMobile ? 12 : 13,
            ),
            child: isMobile
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          iconBox,
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14.5,
                                height: 1.25,
                                color: AppTheme.getTextPrimaryColor(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: AppTheme.getBorderColor(
                          context,
                        ).withValues(alpha: 0.65),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              subtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.3,
                                color: AppTheme.getTextSecondaryColor(context),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          _statusChip(badgeLabel),
                        ],
                      ),
                    ],
                  )
                : Row(
                    children: [
                      iconBox,
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14.5,
                                color: AppTheme.getTextPrimaryColor(context),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppTheme.getTextSecondaryColor(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      _statusChip(badgeLabel),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildLabReportListCard(
    Map<String, dynamic> req, {
    required bool isSelected,
    required VoidCallback onTap,
    bool isMobile = false,
  }) {
    final status = req['status']?.toString() ?? 'Pending';
    final isCompleted = status.toLowerCase() == 'completed';
    final doctor = (req['doctor_name'] ?? '').toString();

    return _buildReportListTileCard(
      icon: isCompleted
          ? Icons.check_circle_outline
          : Icons.hourglass_bottom_rounded,
      iconColor: isCompleted
          ? const Color(0xFF16A34A)
          : const Color(0xFFD97706),
      title: req['test_name']?.toString() ?? 'Lab Test',
      subtitle:
          '${req['order_source'] ?? 'OPD'}${doctor.isNotEmpty ? ' • Dr. $doctor' : ''} • ${_formatDate(req['created_at'])}',
      badgeLabel: status,
      isSelected: isSelected,
      isMobile: isMobile,
      onTap: onTap,
    );
  }

  Widget _buildDocumentListCard(
    Map<String, dynamic> doc, {
    required bool isSelected,
    required VoidCallback onTap,
    bool isMobile = false,
  }) {
    final title = doc['title']?.toString().trim().isNotEmpty == true
        ? doc['title'].toString()
        : (doc['file_name']?.toString() ?? 'Medical Document');
    final docDoctor = doc['doctor_name']?.toString() ?? '';
    final docType = doc['document_type']?.toString() ?? 'Document';

    return _buildReportListTileCard(
      icon: Icons.folder_shared_outlined,
      iconColor: AppTheme.primaryColor,
      title: title,
      subtitle:
          '${docDoctor.isNotEmpty ? 'Dr. $docDoctor • ' : ''}${_formatDate(doc['created_at'] ?? doc['uploaded_at'])}',
      badgeLabel: docType,
      isSelected: isSelected,
      isMobile: isMobile,
      onTap: onTap,
    );
  }

  Widget _buildDischargeSummaryListCard(
    Map<String, dynamic> s, {
    required bool isSelected,
    required VoidCallback onTap,
    bool isMobile = false,
  }) {
    final ward = s['ward_type']?.toString().trim().isNotEmpty == true
        ? s['ward_type'].toString()
        : 'IPD';

    return _buildReportListTileCard(
      icon: Icons.description_outlined,
      iconColor: AppTheme.primaryColor,
      title: '$ward Discharge Summary',
      subtitle:
          'IPD • Bed ${s['bed_number'] ?? '--'} • Dr. ${s['doctor_name'] ?? '--'} • ${_formatDate(s['discharge_date'])}',
      badgeLabel: 'Verified',
      isSelected: isSelected,
      isMobile: isMobile,
      onTap: onTap,
    );
  }

  Widget _buildReportInspectorCard(Map<String, dynamic> selectedItem) {
    final kind = selectedItem['kind']?.toString() ?? 'lab';
    final data = Map<String, dynamic>.from(selectedItem['data'] as Map);

    if (kind == 'discharge') {
      final structured = data['structured_discharge_data'] is Map
          ? Map<String, dynamic>.from(data['structured_discharge_data'] as Map)
          : <String, dynamic>{};
      final clinical = structured['clinical_summary'] is Map
          ? Map<String, dynamic>.from(structured['clinical_summary'] as Map)
          : <String, dynamic>{};

      final diagnosis = (data['diagnosis'] ?? clinical['final_diagnosis'] ?? '')
          .toString()
          .trim();
      final treatmentSummary =
          (data['treatment_summary'] ??
                  clinical['treatment_summary'] ??
                  data['discharge_summary'] ??
                  '')
              .toString()
              .trim();
      final medicationPlan =
          (data['medication_plan'] ?? clinical['medication_plan'] ?? '')
              .toString()
              .trim();
      final instructions =
          (data['discharge_instructions'] ??
                  clinical['discharge_instructions'] ??
                  '')
              .toString()
              .trim();
      final rawFollowUp =
          (data['follow_up_date'] ?? clinical['follow_up_date'] ?? '')
              .toString()
              .trim();
      final followUpText = rawFollowUp.isNotEmpty
          ? _formatDate(rawFollowUp, fallback: rawFollowUp)
          : '';

      final hydratedAdmission = <String, dynamic>{
        ...data,
        'patient_name': _patient['name'] ?? 'Patient',
        'patient_display_id': _patient['patient_id'] ?? _patient['id'],
        'patient_age': _patient['age'],
        'patient_gender': _patient['gender'],
      };
      final ward = data['ward_type']?.toString().trim().isNotEmpty == true
          ? data['ward_type'].toString()
          : 'IPD';

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppTheme.getCardColor(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.getBorderColor(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'REPORT INSPECTOR',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ),
                _statusChip('Verified'),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '$ward Discharge Summary',
              style: TextStyle(
                fontSize: 17.5,
                fontWeight: FontWeight.bold,
                color: AppTheme.getTextPrimaryColor(context),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'IPD • Bed ${data['bed_number'] ?? '--'} • Dr. ${data['doctor_name'] ?? '--'} • ${_formatDate(data['discharge_date'])}',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.getTextSecondaryColor(context),
              ),
            ),
            Divider(height: 24, color: AppTheme.getBorderColor(context)),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _neutralSurface(context),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppTheme.getBorderColor(
                    context,
                  ).withValues(alpha: 0.6),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (diagnosis.isNotEmpty)
                    _dischargeInfoRow('Final Diagnosis', diagnosis),
                  if (treatmentSummary.isNotEmpty)
                    _dischargeInfoRow('Treatment Summary', treatmentSummary),
                  if (medicationPlan.isNotEmpty)
                    _dischargeInfoRow('Discharge Medications', medicationPlan),
                  if (followUpText.isNotEmpty)
                    _dischargeInfoRow(
                      'Follow-up Date',
                      followUpText,
                      isLast: instructions.isEmpty,
                    ),
                  if (instructions.isNotEmpty)
                    _dischargeInfoRow(
                      'Discharge Advice',
                      instructions,
                      isLast: true,
                    ),
                  if (diagnosis.isEmpty &&
                      treatmentSummary.isEmpty &&
                      medicationPlan.isEmpty &&
                      instructions.isEmpty)
                    Text(
                      'Verified inpatient discharge record ready for review.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.getTextSecondaryColor(context),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton.icon(
                onPressed: () {
                  DischargeSummaryPreviewDialog.show(
                    context,
                    admission: hydratedAdmission,
                    finalDiagnosis: diagnosis,
                    treatmentSummary: treatmentSummary,
                    medicationPlan: medicationPlan,
                    dischargeInstructions: instructions.isNotEmpty
                        ? instructions
                        : null,
                    followUpDate: followUpText.isNotEmpty ? followUpText : null,
                  );
                },
                icon: const Icon(Icons.description_outlined, size: 17),
                label: const Text(
                  'View Full Report',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (kind == 'doc') {
      final docTitle = data['title']?.toString().trim().isNotEmpty == true
          ? data['title'].toString()
          : (data['file_name']?.toString() ?? 'Medical Document');
      final docUrl =
          (data['file_url'] ?? data['url'] ?? data['attachment_url'] ?? '')
              .toString()
              .trim();

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppTheme.getCardColor(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.getBorderColor(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'REPORT INSPECTOR',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ),
                _statusChip(data['document_type']?.toString() ?? 'Document'),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              docTitle,
              style: TextStyle(
                fontSize: 17.5,
                fontWeight: FontWeight.bold,
                color: AppTheme.getTextPrimaryColor(context),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${(data['doctor_name'] ?? '').toString().isNotEmpty ? 'Dr. ${data['doctor_name']} • ' : ''}${_formatDate(data['created_at'] ?? data['uploaded_at'])}',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.getTextSecondaryColor(context),
              ),
            ),
            Divider(height: 24, color: AppTheme.getBorderColor(context)),
            ConsultationDocumentsView(documents: [data]),
            if (docUrl.isNotEmpty) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton.icon(
                  onPressed: () =>
                      showDocumentViewer(context, docUrl, docTitle),
                  icon: const Icon(Icons.description_outlined, size: 17),
                  label: const Text(
                    'View Full Report',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    // Lab report inspector
    final status = data['status']?.toString() ?? 'Pending';
    final isCompleted = status.toLowerCase() == 'completed';
    final resultsList = _extractLabResults(data);
    final attachmentUrl = data['attachment_url']?.toString().trim() ?? '';
    final machineName = data['machine_name']?.toString().trim() ?? '';
    final remarks = data['remarks']?.toString().trim() ?? '';

    final String summaryText;
    if (remarks.isNotEmpty) {
      summaryText = remarks;
    } else if (isCompleted) {
      summaryText = machineName.isNotEmpty
          ? 'Results automatically retrieved, analyzed, and uploaded by $machineName.'
          : 'Laboratory results verified and ready for review.';
    } else if (status == 'Sample Collected') {
      summaryText =
          'Sample collected and processing in laboratory. Verified parameters will appear once finalized.';
    } else {
      summaryText =
          'Sample collection pending. Your report will appear once completed.';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.getBorderColor(context)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'REPORT INSPECTOR',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ),
              _statusChip(status),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            data['test_name']?.toString() ?? 'Lab Test',
            style: TextStyle(
              fontSize: 17.5,
              fontWeight: FontWeight.bold,
              color: AppTheme.getTextPrimaryColor(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${data['order_source'] ?? 'OPD'}${(data['doctor_name'] ?? '').toString().isNotEmpty ? ' • Dr. ${data['doctor_name']}' : ''} • ${_formatDate(data['created_at'])}',
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.getTextSecondaryColor(context),
            ),
          ),
          Divider(height: 24, color: AppTheme.getBorderColor(context)),
          Text(
            summaryText,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: AppTheme.getTextSecondaryColor(context),
            ),
          ),
          const SizedBox(height: 14),
          if (resultsList.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: _neutralSurface(context),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppTheme.getBorderColor(
                    context,
                  ).withValues(alpha: 0.6),
                ),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 4,
                          child: Text(
                            'Parameter',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.getTextSecondaryColor(context),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            'Result',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.getTextSecondaryColor(context),
                            ),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Text(
                            'Reference',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.getTextSecondaryColor(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: AppTheme.getBorderColor(context)),
                  for (int i = 0; i < resultsList.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        color: AppTheme.getBorderColor(
                          context,
                        ).withValues(alpha: 0.5),
                      ),
                    Builder(
                      builder: (_) {
                        final row = resultsList[i];
                        final param = (row['parameter'] ?? row['name'] ?? '--')
                            .toString();
                        final val = (row['value'] ?? row['result'] ?? '--')
                            .toString();
                        final unit = (row['unit'] ?? '').toString().trim();
                        final ref =
                            (row['reference_range'] ??
                                    row['normal_range'] ??
                                    row['range'] ??
                                    '--')
                                .toString();
                        final flag = (row['status'] ?? row['flag'] ?? 'Normal')
                            .toString()
                            .toLowerCase();
                        final isAbnormal =
                            flag == 'high' ||
                            flag == 'low' ||
                            flag == 'critical' ||
                            flag == 'abnormal';

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 4,
                                child: Text(
                                  param,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.getTextPrimaryColor(
                                      context,
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  unit.isNotEmpty ? '$val $unit' : val,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: isAbnormal
                                        ? AppTheme.dangerColor
                                        : AppTheme.getTextPrimaryColor(context),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  ref,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.getTextSecondaryColor(
                                      context,
                                    ),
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
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _neutralSurface(context),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppTheme.getBorderColor(
                    context,
                  ).withValues(alpha: 0.6),
                ),
              ),
              child: Text(
                isCompleted
                    ? 'No structured parameters listed. Open the full report to review details.'
                    : 'Parameters will be displayed once laboratory analysis is complete.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.getTextSecondaryColor(context),
                ),
              ),
            ),
          if (isCompleted || attachmentUrl.isNotEmpty) ...[
            Builder(
              builder: (_) {
                final effectiveFileUrl = _resolveLabReportUrl(data);
                if (effectiveFileUrl.isEmpty) return const SizedBox.shrink();
                final displayFileName = _extractLabFileName(
                  effectiveFileUrl,
                  data,
                );
                final isImg = _isImageUrl(displayFileName);
                final isAutoPdf =
                    !_isExternalReportUrl(attachmentUrl) ||
                    attachmentUrl.contains('/lab_reports/lab_report_');

                return Column(
                  children: [
                    const SizedBox(height: 16),
                    InkWell(
                      onTap: () => showDocumentViewer(
                        context,
                        effectiveFileUrl,
                        '${data['test_name'] ?? 'Lab'} Report',
                        fileName: displayFileName,
                      ),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: _neutralSurface(context),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppTheme.primaryColor.withValues(
                              alpha: 0.35,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color:
                                    (isImg
                                            ? AppTheme.primaryColor
                                            : AppTheme.dangerColor)
                                        .withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                isImg
                                    ? Icons.image_outlined
                                    : Icons.picture_as_pdf_rounded,
                                size: 18,
                                color: isImg
                                    ? AppTheme.primaryColor
                                    : AppTheme.dangerColor,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isAutoPdf
                                        ? 'Lab Report PDF'
                                        : 'Attached Report File',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.getTextSecondaryColor(
                                        context,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    displayFileName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.getTextPrimaryColor(
                                        context,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              onPressed: () => showDocumentViewer(
                                context,
                                effectiveFileUrl,
                                '${data['test_name'] ?? 'Lab'} Report',
                                fileName: displayFileName,
                              ),
                              icon: const Icon(
                                Icons.visibility_outlined,
                                size: 15,
                              ),
                              label: const Text(
                                'View',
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
                                  horizontal: 12,
                                  vertical: 0,
                                ),
                                minimumSize: const Size(0, 32),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton.icon(
                onPressed: () =>
                    _showLabReportDialog(data, resultsList, attachmentUrl),
                icon: const Icon(Icons.description_outlined, size: 17),
                label: const Text(
                  'View Full Report',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  bool _isExternalReportUrl(String url) {
    final lower = url.trim().toLowerCase();
    return lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('/assets/') ||
        lower.startsWith('/api/') ||
        lower.startsWith('data:');
  }

  bool _isImageUrl(String url) {
    final target = url.trim().split('?').first.toLowerCase();
    return target.endsWith('.jpg') ||
        target.endsWith('.jpeg') ||
        target.endsWith('.png') ||
        target.endsWith('.gif') ||
        target.endsWith('.webp');
  }

  String _resolveLabReportUrl(Map<String, dynamic> req) {
    final att = (req['attachment_url'] ?? '').toString().trim();
    if (_isExternalReportUrl(att)) return att;
    final isCompleted =
        (req['status'] ?? '').toString().toLowerCase() == 'completed';
    if (isCompleted && req['id'] != null) {
      return '${ApiEndpoints.baseUrl}/lab/requests/${req['id']}/pdf';
    }
    return '';
  }

  String _extractLabFileName(String url, Map<String, dynamic> req) {
    final trimmed = url.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.pathSegments.isNotEmpty) {
      var seg = uri.pathSegments.last;
      if (seg.toLowerCase() == 'pdf') {
        return '${(req['test_name'] ?? 'Lab').toString().replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}_Report_${req['id'] ?? ''}.pdf';
      }
      try {
        seg = Uri.decodeComponent(seg);
      } catch (_) {}
      return seg.replaceFirst(RegExp(r'^\d{10,}_'), '');
    }
    return '${(req['test_name'] ?? 'Lab').toString().replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}_Report_${req['id'] ?? ''}.pdf';
  }

  void _showLabReportDialog(
    Map<String, dynamic> req,
    List<Map<String, dynamic>> resultsList,
    String attachmentUrl,
  ) {
    final testName = req['test_name']?.toString() ?? 'Laboratory Report';
    final status = req['status']?.toString() ?? 'Pending';
    final patientName = _patient['name']?.toString() ?? 'Patient';
    final patientId = _patient['patient_id']?.toString() ?? '--';
    final doctorName = req['doctor_name']?.toString() ?? '--';
    final remarks = req['remarks']?.toString() ?? '';
    final machineName = req['machine_name']?.toString() ?? '';
    final techName = req['technician_name']?.toString() ?? '';
    final completedAt =
        req['actual_completion_at'] ?? req['updated_at'] ?? req['created_at'];

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: Container(
          width: 680,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.85,
          ),
          color: AppTheme.getCardColor(ctx),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Report Header
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                color: AppTheme.primaryColor,
                child: Row(
                  children: [
                    Image.asset(
                      'assets/image/sriPonniLogo.png',
                      width: 36,
                      height: 36,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.local_hospital_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'SRI PONNI MEDICAL CENTRE — LAB REPORT',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.4,
                            ),
                          ),
                          Text(
                            testName,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close, color: Colors.white),
                      tooltip: 'Close',
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Patient & Order Info Box
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.isDark(ctx)
                              ? AppTheme.darkSurfaceColor
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppTheme.getBorderColor(ctx),
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Patient: $patientName ($patientId)',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13.5,
                                      color: AppTheme.getTextPrimaryColor(ctx),
                                    ),
                                  ),
                                ),
                                _statusChip(status),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Ordered By: Dr. $doctorName (${req['order_source'] ?? 'OPD'})',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: AppTheme.getTextSecondaryColor(
                                        ctx,
                                      ),
                                    ),
                                  ),
                                ),
                                Text(
                                  'Date: ${_formatDateTime(completedAt)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.getTextSecondaryColor(ctx),
                                  ),
                                ),
                              ],
                            ),
                            if (techName.isNotEmpty ||
                                machineName.isNotEmpty ||
                                attachmentUrl.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  [
                                    if (techName.isNotEmpty)
                                      'Technician: $techName',
                                    if (machineName.isNotEmpty)
                                      'Analyzer: $machineName',
                                    if (attachmentUrl.isNotEmpty)
                                      'File: ${_isExternalReportUrl(attachmentUrl) ? _extractLabFileName(attachmentUrl, req) : attachmentUrl}',
                                  ].join(' • '),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppTheme.getTextSecondaryColor(ctx),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Test Results',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.getTextPrimaryColor(ctx),
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (resultsList.isEmpty)
                        Text(
                          'Structured test parameters are not yet available for this order.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.getTextSecondaryColor(ctx),
                          ),
                        )
                      else
                        Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppTheme.getBorderColor(ctx),
                            ),
                          ),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: DataTable(
                              columnSpacing: 22,
                              columns: const [
                                DataColumn(
                                  label: Text(
                                    'Parameter',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Result',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Unit',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Reference Range',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                                DataColumn(
                                  label: Text(
                                    'Flag',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                              ],
                              rows: resultsList.map((row) {
                                final flag =
                                    (row['status'] ?? row['flag'] ?? 'Normal')
                                        .toString();
                                final isAbnormal =
                                    flag.toLowerCase() == 'high' ||
                                    flag.toLowerCase() == 'low' ||
                                    flag.toLowerCase() == 'critical' ||
                                    flag.toLowerCase() == 'abnormal';
                                return DataRow(
                                  cells: [
                                    DataCell(
                                      Text(
                                        (row['parameter'] ??
                                                row['name'] ??
                                                '--')
                                            .toString(),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        (row['value'] ?? row['result'] ?? '--')
                                            .toString(),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: isAbnormal
                                              ? AppTheme.dangerColor
                                              : null,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text((row['unit'] ?? '').toString()),
                                    ),
                                    DataCell(
                                      Text(
                                        (row['reference_range'] ??
                                                row['normal_range'] ??
                                                row['range'] ??
                                                '--')
                                            .toString(),
                                      ),
                                    ),
                                    DataCell(_statusChip(flag, subtle: true)),
                                  ],
                                );
                              }).toList(),
                            ),
                          ),
                        ),
                      if (remarks.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(
                          'Remarks / Observations',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.getTextPrimaryColor(ctx),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          remarks,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.getTextSecondaryColor(ctx),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: AppTheme.getBorderColor(ctx)),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (_resolveLabReportUrl(req).isNotEmpty) ...[
                      OutlinedButton.icon(
                        onPressed: () {
                          final url = _resolveLabReportUrl(req);
                          final fileName = _extractLabFileName(url, req);
                          showDocumentViewer(
                            ctx,
                            url,
                            '$testName Report',
                            fileName: fileName,
                          );
                        },
                        icon: const Icon(
                          Icons.picture_as_pdf_rounded,
                          size: 16,
                        ),
                        label: const Text('View File / PDF'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.primaryColor,
                          side: BorderSide(
                            color: AppTheme.primaryColor.withValues(alpha: 0.5),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    ElevatedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Close'),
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

  Widget _dischargeInfoRow(String label, String value, {bool isLast = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: AppTheme.getTextSecondaryColor(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.4,
              color: AppTheme.getTextPrimaryColor(context),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDob(dynamic raw) {
    if (raw == null) return '--';
    final str = raw.toString().trim();
    if (str.isEmpty) return '--';
    final dt = DateTime.tryParse(str);
    if (dt != null) {
      return DateFormat('dd/MM/yyyy').format(dt.isUtc ? dt.toLocal() : dt);
    }
    return str;
  }

  // ===========================================================================
  // TAB 4: PROFILE
  // ===========================================================================
  Widget _buildMyWalletTab(bool isMobile) {
    final patientId = int.tryParse((_patient['id'] ?? '').toString()) ?? 0;
    final patientDisplayId = (_patient['patient_id'] ?? '').toString();
    return _PatientMyWalletTab(
      isMobile: isMobile,
      patientId: patientId,
      patientDisplayId: patientDisplayId,
      patientDetails: {
        ..._patient,
        'patient_display_id': _patient['patient_id'] ?? _patient['id'],
      },
      onAppointmentBooked: _loadPortalData,
    );
  }

  Widget _buildProfileTab(bool isMobile) {
    final name = _patient['name']?.toString().trim().isNotEmpty == true
        ? _patient['name'].toString()
        : 'Patient';
    final initial = name[0].toUpperCase();
    final patientId = _patient['patient_id']?.toString() ?? '--';

    final ageStr = (_patient['age'] ?? '').toString().trim();
    final genderStr = (_patient['gender'] ?? '').toString().trim();
    final ageGenderText = [
      if (ageStr.isNotEmpty) '$ageStr years',
      if (genderStr.isNotEmpty) genderStr,
    ].join(' • ');

    final emergencyName = [
      _patient['emergency_contact_name'],
      if ((_patient['emergency_contact_relation'] ?? '')
          .toString()
          .trim()
          .isNotEmpty)
        '(${_patient['emergency_contact_relation']})',
    ].where((v) => v != null && v.toString().trim().isNotEmpty).join(' ');
    final emergencyPhone = (_patient['emergency_contact_phone'] ?? '')
        .toString()
        .trim();

    final addressText = [
      _patient['address'],
      _patient['address_line_2'],
      _patient['district'],
      _patient['pincode'],
    ].where((v) => v != null && v.toString().trim().isNotEmpty).join(', ');

    final bloodGroup = (_patient['blood_group'] ?? '').toString().trim();
    final allergies = (_patient['allergies'] ?? '').toString().trim();
    final chronicConditions = (_patient['chronic_conditions'] ?? '')
        .toString()
        .trim();

    final identityCard = Container(
      width: isMobile ? double.infinity : 275,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.getBorderColor(context)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 6),
          CircleAvatar(
            radius: 34,
            backgroundColor: AppTheme.primaryColor,
            child: Text(
              initial,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            name,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppTheme.getTextPrimaryColor(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            patientId,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: AppTheme.getTextSecondaryColor(context),
            ),
          ),
          if (ageGenderText.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: _neutralSurface(context),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppTheme.getBorderColor(
                    context,
                  ).withValues(alpha: 0.6),
                ),
              ),
              child: Text(
                ageGenderText,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.getTextPrimaryColor(context),
                ),
              ),
            ),
          ],
          Divider(height: 28, color: AppTheme.getBorderColor(context)),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _neutralSurface(context),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppTheme.getBorderColor(context).withValues(alpha: 0.6),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'EMERGENCY CONTACT',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: AppTheme.getTextSecondaryColor(context),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  emergencyName.isNotEmpty ? emergencyName : 'Not recorded',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.getTextPrimaryColor(context),
                  ),
                ),
                if (emergencyPhone.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    emergencyPhone,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.getTextSecondaryColor(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    final contactCard = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.getBorderColor(context)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.contact_mail_outlined,
                size: 18,
                color: AppTheme.primaryColor,
              ),
              const SizedBox(width: 8),
              Text(
                'Contact & Demographics',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.getTextPrimaryColor(context),
                ),
              ),
            ],
          ),
          Divider(height: 24, color: AppTheme.getBorderColor(context)),
          if (isMobile) ...[
            _profileFieldCell('Mobile Number', _patient['phone']?.toString()),
            const SizedBox(height: 12),
            _profileFieldCell('Email Address', _patient['email']?.toString()),
            const SizedBox(height: 12),
            _profileFieldCell('Date of Birth', _formatDob(_patient['dob'])),
            const SizedBox(height: 12),
            _profileFieldCell('Residential Address', addressText),
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _profileFieldCell(
                    'Mobile Number',
                    _patient['phone']?.toString(),
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: _profileFieldCell(
                    'Email Address',
                    _patient['email']?.toString(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _profileFieldCell(
                    'Date of Birth',
                    _formatDob(_patient['dob']),
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: _profileFieldCell('Residential Address', addressText),
                ),
              ],
            ),
          ],
        ],
      ),
    );

    final clinicalCard = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.getBorderColor(context)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.medical_information_outlined,
                size: 18,
                color: AppTheme.primaryColor,
              ),
              const SizedBox(width: 8),
              Text(
                'Clinical Baseline',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.getTextPrimaryColor(context),
                ),
              ),
            ],
          ),
          Divider(height: 24, color: AppTheme.getBorderColor(context)),
          if (isMobile) ...[
            _clinicalBaselineTile(
              'Blood Group',
              bloodGroup.isNotEmpty ? bloodGroup : 'Not recorded',
            ),
            const SizedBox(height: 10),
            _clinicalBaselineTile(
              'Allergies',
              allergies.isNotEmpty ? allergies : 'None reported',
            ),
            const SizedBox(height: 10),
            _clinicalBaselineTile(
              'Chronic Conditions',
              chronicConditions.isNotEmpty
                  ? chronicConditions
                  : 'None reported',
            ),
          ] else
            Row(
              children: [
                Expanded(
                  child: _clinicalBaselineTile(
                    'Blood Group',
                    bloodGroup.isNotEmpty ? bloodGroup : 'Not recorded',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _clinicalBaselineTile(
                    'Allergies',
                    allergies.isNotEmpty ? allergies : 'None reported',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _clinicalBaselineTile(
                    'Chronic Conditions',
                    chronicConditions.isNotEmpty
                        ? chronicConditions
                        : 'None reported',
                  ),
                ),
              ],
            ),
        ],
      ),
    );

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      child: isMobile
          ? Column(
              children: [
                identityCard,
                const SizedBox(height: 14),
                contactCard,
                const SizedBox(height: 14),
                clinicalCard,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                identityCard,
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    children: [
                      contactCard,
                      const SizedBox(height: 18),
                      clinicalCard,
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _profileFieldCell(String label, String? value) {
    final display = (value == null || value.trim().isEmpty)
        ? '--'
        : value.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: AppTheme.getTextSecondaryColor(context),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          display,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.getTextPrimaryColor(context),
          ),
        ),
      ],
    );
  }

  Widget _clinicalBaselineTile(String label, String value) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: _neutralSurface(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppTheme.getBorderColor(context).withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: AppTheme.getTextSecondaryColor(context),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: AppTheme.getTextPrimaryColor(context),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // SHARED UI HELPERS
  // ===========================================================================
  Color _neutralSurface(BuildContext ctx) {
    return AppTheme.isDark(ctx)
        ? AppTheme.darkSurfaceColor
        : const Color(0xFFF8FAFC);
  }

  Widget _buildFilterToolbar({
    required bool isMobile,
    required String searchHint,
    required ValueChanged<String> onSearchChanged,
    required List<MapEntry<String, String>> filters,
    required String selectedFilter,
    required ValueChanged<String> onFilterSelected,
  }) {
    final searchField = SizedBox(
      width: isMobile ? double.infinity : 290,
      height: 40,
      child: TextField(
        onChanged: onSearchChanged,
        style: TextStyle(
          fontSize: 13,
          color: AppTheme.getTextPrimaryColor(context),
        ),
        decoration: InputDecoration(
          hintText: searchHint,
          hintStyle: TextStyle(
            fontSize: 12.5,
            color: AppTheme.getTextSecondaryColor(context),
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 18,
            color: AppTheme.getTextSecondaryColor(context),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 0,
          ),
          filled: true,
          fillColor: AppTheme.getCardColor(context),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: AppTheme.getBorderColor(context)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: AppTheme.getBorderColor(context)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(
              color: AppTheme.primaryColor,
              width: 1.4,
            ),
          ),
        ),
      ),
    );

    final chips = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: filters.map((entry) {
        final isSel = selectedFilter == entry.key;
        return InkWell(
          onTap: () => onFilterSelected(entry.key),
          borderRadius: BorderRadius.circular(20),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: isSel
                  ? AppTheme.primaryColor
                  : AppTheme.getCardColor(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSel
                    ? AppTheme.primaryColor
                    : AppTheme.getBorderColor(context),
              ),
            ),
            child: Text(
              entry.value,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: isSel
                    ? Colors.white
                    : AppTheme.getTextPrimaryColor(context),
              ),
            ),
          ),
        );
      }).toList(),
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [chips, const SizedBox(height: 10), searchField],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: chips),
        const SizedBox(width: 16),
        searchField,
      ],
    );
  }

  Widget _buildEmptyTabCard(IconData icon, String title, String subtitle) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.getBorderColor(context)),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 46,
            color: AppTheme.getTextSecondaryColor(
              context,
            ).withValues(alpha: 0.6),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppTheme.getTextPrimaryColor(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: AppTheme.getTextSecondaryColor(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusChip(String status, {bool subtle = false}) {
    final lower = status.toLowerCase();
    Color color = AppTheme.primaryColor;
    if (lower == 'completed' ||
        lower == 'dispensed' ||
        lower == 'paid' ||
        lower == 'verified' ||
        lower == 'normal') {
      color = const Color(0xFF16A34A);
    } else if (lower == 'cancelled' ||
        lower == 'high' ||
        lower == 'low' ||
        lower == 'critical' ||
        lower == 'abnormal') {
      color = AppTheme.dangerColor;
    } else if (lower == 'pending' ||
        lower == 'waiting' ||
        lower == 'unpaid' ||
        lower == 'sample collected') {
      color = const Color(0xFFD97706);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: subtle ? 0.08 : 0.14),
        borderRadius: BorderRadius.circular(20),
        border: subtle ? Border.all(color: color.withValues(alpha: 0.3)) : null,
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}

class _OverviewKpiData {
  final String value;
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _OverviewKpiData({
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

class _PatientMyWalletTab extends StatefulWidget {
  final bool isMobile;
  final int patientId;
  final String patientDisplayId;
  final Map<String, dynamic> patientDetails;
  final Future<void> Function() onAppointmentBooked;

  const _PatientMyWalletTab({
    required this.isMobile,
    required this.patientId,
    required this.patientDisplayId,
    required this.patientDetails,
    required this.onAppointmentBooked,
  });

  @override
  State<_PatientMyWalletTab> createState() => _PatientMyWalletTabState();
}

class _PatientMyWalletTabState extends State<_PatientMyWalletTab> {
  final LoyaltyCoinsController _ctrl = LoyaltyCoinsController();
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic> _wallet = {};
  List<Map<String, dynamic>> _purchases = [];
  Map<String, dynamic> _membershipSummary = {};
  Map<String, dynamic> _hospitalRedemptionInfo = {};
  Map<String, dynamic> _consultationOptions = {};
  bool _isLoadingConsultationOptions = true;
  String? _consultationOptionsError;
  String? _selectedDoctorId;
  String? _selectedConsultationType;
  DateTime? _selectedAppointmentDate;
  TimeOfDay? _selectedAppointmentTime;
  bool _isBookingConsultation = false;
  String _bookingRequestKey = '';

  final TextEditingController _redeemCoinsCtrl = TextEditingController();
  final TextEditingController _sampleBillCtrl = TextEditingController(
    text: '1000',
  );
  final TextEditingController _consultationReasonCtrl = TextEditingController();
  Map<String, dynamic>? _redeemPreview;

  @override
  void initState() {
    super.initState();
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    _selectedAppointmentDate = DateTime(
      tomorrow.year,
      tomorrow.month,
      tomorrow.day,
    );
    _selectedAppointmentTime = const TimeOfDay(hour: 9, minute: 0);
    _bookingRequestKey = _ctrl.newConsultationRequestKey();
    _loadData();
  }

  @override
  void dispose() {
    _redeemCoinsCtrl.dispose();
    _sampleBillCtrl.dispose();
    _consultationReasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (widget.patientId <= 0) {
      setState(() {
        _isLoading = false;
        _error = 'Patient profile not loaded yet.';
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _ctrl.fetchWallet(widget.patientId),
        _ctrl.fetchPurchases(widget.patientId),
        _ctrl.fetchPatientMembershipSummary(widget.patientId),
        _ctrl.fetchHospitalRedemptionInfo(widget.patientId),
      ]);
      if (!mounted) return;
      setState(() {
        _wallet = results[0] as Map<String, dynamic>;
        _purchases = results[1] as List<Map<String, dynamic>>;
        _membershipSummary = results[2] as Map<String, dynamic>;
        _hospitalRedemptionInfo = results[3] as Map<String, dynamic>;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
    await _loadConsultationOptions();
  }

  Future<void> _loadConsultationOptions() async {
    if (!mounted) return;
    setState(() {
      _isLoadingConsultationOptions = true;
      _consultationOptionsError = null;
    });
    try {
      final options = await _ctrl.fetchConsultationOptions();
      if (!mounted) return;
      final doctors = (options['eligible_doctors'] as List? ?? [])
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      final types = (options['eligible_consultation_types'] as List? ?? [])
          .map((item) => item.toString())
          .toList();
      setState(() {
        _consultationOptions = options;
        if (!doctors.any(
          (doctor) => doctor['doctor_id'].toString() == _selectedDoctorId,
        )) {
          _selectedDoctorId = doctors.isEmpty
              ? null
              : doctors.first['doctor_id'].toString();
        }
        if (!types.contains(_selectedConsultationType)) {
          _selectedConsultationType = types.isEmpty ? null : types.first;
        }
        _isLoadingConsultationOptions = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _consultationOptionsError = e.toString().replaceFirst(
          'Exception: ',
          '',
        );
        _isLoadingConsultationOptions = false;
      });
    }
  }

  Future<void> _activateMembershipAsPatient() async {
    final settings = Map<String, dynamic>.from(
      (_membershipSummary['settings'] as Map?) ?? <String, dynamic>{},
    );
    final membership = _membershipSummary['membership'] as Map?;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => MonthlyMembershipRegistrationDialog(
        controller: _ctrl,
        settings: settings,
        performedBy: 'Patient Portal',
        hideMobileLookup: true,
        initialPatient: widget.patientDetails,
        initialMembership: membership == null
            ? null
            : Map<String, dynamic>.from(membership),
        isPatientRegistration: true,
      ),
    );
    if (result == null) return;

    await _loadData();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Membership ${result['membership_code'] ?? ''} is active.',
          ),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _selectConsultationDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final selectedDate = _selectedAppointmentDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate == null || selectedDate.isBefore(today)
          ? today
          : selectedDate,
      firstDate: today,
      lastDate: DateTime(today.year + 1, today.month, today.day),
    );
    if (picked != null && mounted) {
      setState(() => _selectedAppointmentDate = picked);
    }
  }

  Future<void> _selectConsultationTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime:
          _selectedAppointmentTime ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked != null && mounted) {
      setState(() => _selectedAppointmentTime = picked);
    }
  }

  Future<void> _bookConsultationWithRewards() async {
    final doctorId = int.tryParse(_selectedDoctorId ?? '');
    final consultationType = _selectedConsultationType;
    final appointmentDate = _selectedAppointmentDate;
    final appointmentTime = _selectedAppointmentTime;
    if (doctorId == null ||
        consultationType == null ||
        appointmentDate == null ||
        appointmentTime == null ||
        _isBookingConsultation) {
      return;
    }

    final requiredCoins =
        int.tryParse(
          (_consultationOptions['consultation_required_coins'] ?? 0).toString(),
        ) ??
        0;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Submit Reward Consultation Request'),
        content: Text(
          'Submit this appointment request for Nurse review and reserve $requiredCoins reward coins? Coins will only be deducted after Nurse confirmation.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Submit Request'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isBookingConsultation = true);
    try {
      final result = await _ctrl.bookConsultationWithRewards(
        doctorId: doctorId,
        appointmentDate: DateFormat('yyyy-MM-dd').format(appointmentDate),
        appointmentTime:
            '${appointmentTime.hour.toString().padLeft(2, '0')}:'
            '${appointmentTime.minute.toString().padLeft(2, '0')}',
        consultationType: consultationType,
        requestKey: _bookingRequestKey,
        reasonForVisit: _consultationReasonCtrl.text,
      );
      if (!mounted) return;
      _bookingRequestKey = _ctrl.newConsultationRequestKey();
      _consultationReasonCtrl.clear();
      final appointment = Map<String, dynamic>.from(
        result['appointment'] as Map? ?? {},
      );
      final requiredCoins =
          _consultationOptions['consultation_required_coins'] ?? 0;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result['already_booked'] == true
                ? 'Your consultation request is already submitted. Your reward balance is up to date.'
                : 'Consultation request submitted for ${appointment['appointment_date'] ?? DateFormat('dd MMM yyyy').format(appointmentDate)} (Pending Nurse Review). $requiredCoins coins reserved.',
          ),
        ),
      );
      await _loadData();
      await widget.onAppointmentBooked();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _isBookingConsultation = false);
    }
  }

  Future<void> _previewRedemption() async {
    final coins = int.tryParse(_redeemCoinsCtrl.text.trim()) ?? 0;
    final billAmt = double.tryParse(_sampleBillCtrl.text.trim()) ?? 0.0;
    if (coins <= 0 || widget.patientId <= 0) return;
    try {
      final prev = await _ctrl.previewRedemption(
        patientId: widget.patientId,
        coinsToRedeem: coins,
        billAmount: billAmt,
      );
      if (mounted) setState(() => _redeemPreview = prev);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
        );
      }
    }
  }

  Widget _buildRewardConsultationBookingCard(
    dynamic availableCoinsValue,
    double cashbackValue,
  ) {
    final availableCoins = int.tryParse(availableCoinsValue.toString()) ?? 0;
    final requiredCoins =
        int.tryParse(
          (_consultationOptions['consultation_required_coins'] ?? 0).toString(),
        ) ??
        0;
    final doctors = (_consultationOptions['eligible_doctors'] as List? ?? [])
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
    final types =
        (_consultationOptions['eligible_consultation_types'] as List? ?? [])
            .map((item) => item.toString())
            .toList();
    final selectedDoctorExists = doctors.any(
      (doctor) => doctor['doctor_id'].toString() == _selectedDoctorId,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Redeem Rewards for Free Doctor Consultation',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 6),
            Text(
              'Available: $availableCoins coins • Cashback value: ${NumberFormat.currency(symbol: '₹', decimalDigits: 2).format(cashbackValue)}',
              style: TextStyle(
                color: Colors.green.shade800,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            if (_isLoadingConsultationOptions)
              const LinearProgressIndicator()
            else if (_consultationOptionsError != null)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _consultationOptionsError!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                  TextButton(
                    onPressed: _loadConsultationOptions,
                    child: const Text('Retry'),
                  ),
                ],
              )
            else if (_consultationOptions['enabled'] != true)
              const Text(
                'Consultation rewards are currently disabled by Admin.',
              )
            else if (doctors.isEmpty || types.isEmpty)
              const Text(
                'No eligible doctors or consultation types are configured.',
              )
            else ...[
              CustomDropdownSearch(
                label: 'Eligible doctor',
                hint: 'Search & select doctor',
                value: selectedDoctorExists ? _selectedDoctorId : null,
                dropdownMap: {
                  for (final doctor in doctors)
                    doctor['doctor_id'].toString():
                        '${doctor['doctor_name']} • ${doctor['department']}',
                },
                height: 52,
                borderColor: Colors.grey.shade300,
                focusedBorderColor: Colors.blue.shade700,
                fillColor: Colors.grey.shade50,
                popupBgColor: Colors.white,
                onChanged: (value) => setState(() => _selectedDoctorId = value),
              ),
              const SizedBox(height: 6),
              Text(
                'Required for each booking: $requiredCoins coins',
                style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _selectConsultationDate,
                    icon: const Icon(Icons.calendar_today_outlined, size: 17),
                    label: Text(
                      _selectedAppointmentDate == null
                          ? 'Choose date'
                          : DateFormat(
                              'EEE, dd MMM yyyy',
                            ).format(_selectedAppointmentDate!),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _selectConsultationTime,
                    icon: const Icon(Icons.access_time, size: 17),
                    label: Text(
                      _selectedAppointmentTime?.format(context) ??
                          'Choose time',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _consultationReasonCtrl,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Reason for consultation (optional)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed:
                      _isBookingConsultation ||
                          availableCoins < requiredCoins ||
                          requiredCoins <= 0 ||
                          !selectedDoctorExists
                      ? null
                      : _bookConsultationWithRewards,
                  icon: _isBookingConsultation
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.event_available_outlined),
                  label: Text(
                    availableCoins < requiredCoins
                        ? 'Need $requiredCoins coins • Available $availableCoins'
                        : 'Request consultation • $requiredCoins coins',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 10),
            ElevatedButton(onPressed: _loadData, child: const Text('Retry')),
          ],
        ),
      );
    }

    final coins = _wallet['coin_balance'] ?? 0;
    final rupeeVal =
        double.tryParse((_wallet['rupee_value'] ?? 0).toString()) ?? 0.0;
    final coinsPerRupee = _wallet['coins_per_rupee'] ?? 10;
    final totalEarned = _wallet['total_coins_earned'] ?? 0;
    final totalRedeemed = _wallet['total_coins_redeemed'] ?? 0;
    final currencyFmt = NumberFormat.currency(symbol: '₹', decimalDigits: 2);
    final numFmt = NumberFormat('#,##0');
    final hasActiveMembership =
        (_membershipSummary['membership']?['live_status'] ?? '') == 'Active' ||
        _wallet['has_active_membership'] == true;
    final reservedCoins =
        int.tryParse((_wallet['reserved_coins'] ?? 0).toString()) ?? 0;
    final patientName =
        (_wallet['patient_name'] ??
                context.read<AuthProvider>().user?.fullname ??
                'Patient')
            .toString();
    final patientDisplayId = widget.patientDisplayId.isNotEmpty
        ? widget.patientDisplayId
        : 'PAT-${widget.patientId}';

    final txnSummary =
        (_hospitalRedemptionInfo['transaction_summary'] as Map?) ?? {};
    final reversedCoins =
        int.tryParse((txnSummary['reversed'] ?? 0).toString()) ?? 0;
    final expiredCoins =
        int.tryParse((txnSummary['expired'] ?? 0).toString()) ?? 0;
    final earnedInt = int.tryParse(totalEarned.toString()) ?? 0;
    final redeemedInt = int.tryParse(totalRedeemed.toString()) ?? 0;
    final coinsInt = int.tryParse(coins.toString()) ?? 0;
    final promoTitle = (_hospitalRedemptionInfo['promo_offer_title'] ?? '')
        .toString()
        .trim();
    final discountHistory =
        (_hospitalRedemptionInfo['membership_discount_history'] as List?) ?? [];
    final redemptionHistory =
        (_hospitalRedemptionInfo['redemption_history'] as List?) ?? [];
    final ledgerTxns =
        (_hospitalRedemptionInfo['transactions'] as List?) ?? [];

    Widget buildStatTile({
      required String label,
      required String value,
      required IconData icon,
      required Color color,
      required double width,
    }) {
      return SizedBox(
        width: width,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    Widget buildSectionHeader({
      required String title,
      required IconData icon,
      required Color color,
      int? count,
    }) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            if (count != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    Widget buildSectionCard(List<Widget> children) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            for (int i = 0; i < children.length; i++) ...[
              children[i],
              if (i != children.length - 1)
                const Divider(height: 1, indent: 16, endIndent: 16, color: Color(0xFFF1F5F9)),
            ],
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: EdgeInsets.all(widget.isMobile ? 16 : 24),
        children: [
          // Hero Wallet Card
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF0A4D68),
                  Color(0xFF086E8C),
                  Color(0xFF0F766E),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0A4D68).withValues(alpha: 0.25),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                children: [
                  Positioned(
                    right: -35,
                    top: -35,
                    child: Container(
                      width: 140,
                      height: 140,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.07),
                      ),
                    ),
                  ),
                  Positioned(
                    left: -25,
                    bottom: -45,
                    child: Container(
                      width: 130,
                      height: 130,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.05),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(widget.isMobile ? 18 : 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 10,
                          runSpacing: 8,
                          children: [
                            const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.account_balance_wallet_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'MY REWARDS WALLET',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ],
                            ),
                            if (hasActiveMembership)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF22C55E).withValues(alpha: 0.22),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: const Color(0xFF86EFAC).withValues(alpha: 0.5),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.verified_rounded,
                                      size: 13,
                                      color: Color(0xFFDCFCE7),
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Active Member',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              InkWell(
                                onTap: _activateMembershipAsPatient,
                                borderRadius: BorderRadius.circular(20),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.card_membership_rounded,
                                        size: 14,
                                        color: Color(0xFF0A4D68),
                                      ),
                                      SizedBox(width: 5),
                                      Text(
                                        'Register Membership',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF0A4D68),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            Text(
                              '${numFmt.format(coinsInt)} Coins',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: widget.isMobile ? 28 : 34,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                '${currencyFmt.format(rupeeVal)}  •  $coinsPerRupee Coins = ₹1',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'ACCOUNT HOLDER',
                                      style: TextStyle(
                                        color: Colors.white60,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      patientName,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  const Text(
                                    'PATIENT ID',
                                    style: TextStyle(
                                      color: Colors.white60,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    patientDisplayId,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Summary KPI Tiles
          LayoutBuilder(
            builder: (context, constraints) {
              const spacing = 10.0;
              final maxW = constraints.maxWidth;
              final int cols = maxW >= 820 ? 5 : (maxW >= 520 ? 3 : 2);
              final tileW = (maxW - spacing * (cols - 1)) / cols;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  buildStatTile(
                    label: 'Earned',
                    value: numFmt.format(earnedInt),
                    icon: Icons.trending_up_rounded,
                    color: const Color(0xFF16A34A),
                    width: tileW,
                  ),
                  buildStatTile(
                    label: 'Redeemed',
                    value: numFmt.format(redeemedInt),
                    icon: Icons.redeem_rounded,
                    color: const Color(0xFFEA580C),
                    width: tileW,
                  ),
                  buildStatTile(
                    label: 'Reserved',
                    value: numFmt.format(reservedCoins),
                    icon: Icons.lock_clock_rounded,
                    color: const Color(0xFF6366F1),
                    width: tileW,
                  ),
                  buildStatTile(
                    label: 'Reversed',
                    value: numFmt.format(reversedCoins),
                    icon: Icons.undo_rounded,
                    color: const Color(0xFF0284C7),
                    width: tileW,
                  ),
                  buildStatTile(
                    label: 'Expired',
                    value: numFmt.format(expiredCoins),
                    icon: Icons.timer_off_rounded,
                    color: const Color(0xFFDC2626),
                    width: tileW,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),

          // Promo Offer Banner
          if (promoTitle.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.amber.shade50, Colors.orange.shade50],
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade100,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      Icons.local_offer_rounded,
                      color: Colors.amber.shade900,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      promoTitle,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: Colors.amber.shade900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Membership Discount History
          if (discountHistory.isNotEmpty) ...[
            buildSectionHeader(
              title: 'Membership Discount History',
              icon: Icons.card_membership_rounded,
              color: const Color(0xFF0F766E),
              count: discountHistory.length,
            ),
            buildSectionCard(
              discountHistory.map((md) {
                final isRev =
                    (md['status'] ?? '').toString().toUpperCase() == 'REVERSED';
                final col = isRev ? Colors.grey : const Color(0xFF0F766E);
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: col.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.card_membership_rounded, color: col, size: 18),
                  ),
                  title: Text(
                    '${md['department']} • ${md['invoice_number'] ?? 'Bill #${md['invoice_id']}'}',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                  ),
                  subtitle: Text(
                    'Original: ₹${md['original_amount']} • ${md['discount_pct']}% off • ${md['status']}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  trailing: Text(
                    '-₹${md['discount_amount']}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                      color: col,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
          ],

          // Reward Redemption History
          if (redemptionHistory.isNotEmpty) ...[
            buildSectionHeader(
              title: 'Reward Redemption History',
              icon: Icons.redeem_rounded,
              color: const Color(0xFFEA580C),
              count: redemptionHistory.length,
            ),
            buildSectionCard(
              redemptionHistory.map((rh) {
                final isRev =
                    (rh['status'] ?? '').toString().toUpperCase() == 'REVERSED';
                final col = isRev ? const Color(0xFF0284C7) : const Color(0xFFEA580C);
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: col.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      isRev ? Icons.undo_rounded : Icons.redeem_rounded,
                      color: col,
                      size: 18,
                    ),
                  ),
                  title: Text(
                    '${rh['department'] ?? 'Pharmacy'} • ${rh['invoice_number'] ?? 'Bill #${rh['pharmacy_bill_id'] ?? '—'}'}',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                  ),
                  subtitle: Text(
                    '${rh['service_name'] ?? 'Hospital Service'} • ${rh['status'] ?? 'COMPLETED'}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                  trailing: Text(
                    '${isRev ? '+' : '-'}${rh['coins_redeemed']} Coins\n(₹${rh['discount_rupees']})',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                      color: col,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
          ],

          // Reward Coin Ledger
          if (ledgerTxns.isNotEmpty) ...[
            buildSectionHeader(
              title: 'Reward Coin Ledger',
              icon: Icons.receipt_long_rounded,
              color: const Color(0xFF0A4D68),
              count: ledgerTxns.length,
            ),
            buildSectionCard(
              ledgerTxns.take(20).map((tx) {
                final tType =
                    (tx['transaction_type'] ?? '').toString().toUpperCase();
                final color = tType == 'EARNED'
                    ? const Color(0xFF16A34A)
                    : (tType == 'REDEEMED'
                        ? const Color(0xFFEA580C)
                        : (tType == 'REVERSED'
                            ? const Color(0xFF0284C7)
                            : const Color(0xFFDC2626)));
                final sign =
                    (tType == 'EARNED' || tType == 'REVERSED') ? '+' : '-';
                final dt = DateTime.tryParse(
                  (tx['created_at'] ?? '').toString(),
                )?.toLocal();
                final dtStr = dt != null
                    ? DateFormat('dd MMM yyyy, hh:mm a').format(dt)
                    : '';
                final billNo = (tx['bill_number'] ?? '').toString();
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      tType == 'EARNED'
                          ? Icons.add_circle_outline_rounded
                          : (tType == 'REDEEMED'
                              ? Icons.remove_circle_outline_rounded
                              : (tType == 'REVERSED'
                                  ? Icons.undo_rounded
                                  : Icons.timer_off_outlined)),
                      color: color,
                      size: 18,
                    ),
                  ),
                  title: Text(
                    '$tType • ${tx['department'] ?? 'Pharmacy'}${billNo.isNotEmpty ? ' • $billNo' : ''}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: color,
                    ),
                  ),
                  subtitle: Text(
                    '${tx['notes'] ?? ''}${dtStr.isNotEmpty ? '\n$dtStr' : ''}',
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                  ),
                  trailing: Text(
                    '$sign${tx['coins']} Coins\n(₹${tx['rupee_value'] ?? 0})',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                      color: color,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
          ],

          // Free Doctor Consultation Booking & Redemptions
          Builder(
            builder: (_) {
              final mem =
                  _membershipSummary['membership'] as Map<String, dynamic>?;
              final consultRedemptions =
                  (_membershipSummary['consultation_redemptions'] as List?) ??
                  [];
              final isActive =
                  (mem?['live_status'] ?? 'Expired') == 'Active';

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isActive) ...[
                    _buildRewardConsultationBookingCard(coins, rupeeVal),
                    const SizedBox(height: 18),
                  ],
                  if (consultRedemptions.isNotEmpty) ...[
                    buildSectionHeader(
                      title: 'Free Doctor Consultation Redemptions',
                      icon: Icons.medical_services_rounded,
                      color: const Color(0xFF16A34A),
                      count: consultRedemptions.length,
                    ),
                    buildSectionCard(
                      consultRedemptions.map((cr) {
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF16A34A).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.medical_services_outlined,
                              color: Color(0xFF16A34A),
                              size: 18,
                            ),
                          ),
                          title: Text(
                            '${cr['consultation_type'] ?? 'OPD'} • ${cr['doctor_name'] ?? 'Doctor'}',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                          ),
                          subtitle: Text(
                            'Appointment #${cr['appointment_id'] ?? '—'} • '
                            '${cr['appointment_date'] ?? 'Date pending'} '
                            '${cr['appointment_time'] ?? ''} • '
                            '${cr['appointment_status'] ?? cr['status'] ?? 'Booked'}',
                            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                          ),
                          trailing: Text(
                            '-${cr['coins_redeemed']} Coins',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFEA580C),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                  ],
                ],
              );
            },
          ),

          // Pharmacy Purchases
          buildSectionHeader(
            title: 'Pharmacy Purchases',
            icon: Icons.local_pharmacy_rounded,
            color: const Color(0xFF0369A1),
            count: _purchases.length,
          ),
          ..._buildPharmacyPurchasesList(currencyFmt),
        ],
      ),
    );
  }

  List<Widget> _buildPharmacyPurchasesList(NumberFormat currencyFmt) {
    if (_purchases.isEmpty) {
      return const [
        Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('No pharmacy purchases found.'),
          ),
        ),
      ];
    }
    return _purchases.map((bill) {
      final items = (bill['items'] as List?) ?? [];
      final totalAmt =
          double.tryParse((bill['total_amount'] ?? 0).toString()) ?? 0.0;
      final discountAmt =
          double.tryParse((bill['discount'] ?? 0).toString()) ?? 0.0;
      final netAmt =
          double.tryParse(
            (bill['net_amount'] ?? bill['total_amount'] ?? 0).toString(),
          ) ??
          0.0;
      final coinsEarned =
          int.tryParse((bill['coins_earned'] ?? 0).toString()) ?? 0;
      final coinsRedeemed =
          int.tryParse((bill['coins_redeemed'] ?? 0).toString()) ?? 0;
      final createdAt = DateTime.tryParse(
        (bill['created_at'] ?? '').toString(),
      )?.toLocal();
      final dateStr = createdAt != null
          ? DateFormat('dd MMM yyyy, hh:mm a').format(createdAt)
          : '—';
      final paymentMethod = (bill['payment_method'] ?? '').toString().trim();
      final paymentMethodLabel = paymentMethod.isNotEmpty
          ? paymentMethod
          : 'N/A';
      final paymentStatus = (bill['payment_status'] ?? 'Unpaid').toString();

      return Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: ExpansionTile(
          title: Text(
            'Bill #${bill['invoice_number'] ?? bill['id']}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: Text(
            '$dateStr • $paymentStatus • ${currencyFmt.format(netAmt)}'
            '${coinsEarned > 0 ? ' • Earned: $coinsEarned Coins' : ''}',
          ),
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Purchase Date: $dateStr'),
                  Text('Invoice No: ${bill['invoice_number'] ?? bill['id']}'),
                  Text(
                    'Patient ID: ${widget.patientDisplayId.isNotEmpty ? widget.patientDisplayId : widget.patientId}',
                  ),
                  Text('Payment Method: $paymentMethodLabel'),
                  Text('Payment Status: $paymentStatus'),
                  Text(
                    'Total Bill Amount: ${currencyFmt.format(netAmt)}'
                    '${discountAmt > 0 ? ' (Subtotal: ${currencyFmt.format(totalAmt)}, Discount: ${currencyFmt.format(discountAmt)})' : ''}',
                  ),
                  if (coinsEarned > 0 || coinsRedeemed > 0)
                    Text(
                      'Cashback Coins Earned: $coinsEarned  |  Coins Redeemed: $coinsRedeemed',
                    ),
                  const Divider(),
                  const Text(
                    'Medicines:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  if (items.isEmpty)
                    const Text('No medicine items recorded.')
                  else
                    ...items.map((it) {
                      final qty = it['quantity'] ?? 1;
                      final unitPrice =
                          double.tryParse((it['unit_price'] ?? 0).toString()) ??
                          0.0;
                      final subtotal =
                          double.tryParse((it['subtotal'] ?? 0).toString()) ??
                          0.0;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '• ${it['item_name'] ?? 'Medicine'} × $qty (${currencyFmt.format(unitPrice)} each)',
                              ),
                            ),
                            Text(
                              currencyFmt.format(subtotal),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ],
        ),
      );
    }).toList();
  }
}
