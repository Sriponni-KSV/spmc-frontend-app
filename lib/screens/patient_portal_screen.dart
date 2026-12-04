import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../controllers/patient_portal_controller.dart';
import '../core/routes/route_constants.dart';
import '../providers/auth_provider.dart';
import '../utils/app_theme.dart';
import '../utils/logout_helper.dart';
import '../utils/sidebar_state.dart';
import '../widgets/app_top_bar_actions.dart';
import '../widgets/consultation_documents_view.dart';
import '../widgets/discharge_summary_preview_dialog.dart';
import '../widgets/document_view_dialog.dart';
import '../widgets/nurse_widgets.dart' show LiveClock;

class PatientPortalScreen extends StatefulWidget {
  final int initialIndex;
  const PatientPortalScreen({super.key, this.initialIndex = 0});

  @override
  State<PatientPortalScreen> createState() => _PatientPortalScreenState();
}

class _PatientPortalScreenState extends State<PatientPortalScreen> {
  final PatientPortalController _controller = PatientPortalController();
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

  // Filter / Search states
  String _apptFilter = 'All'; // All, Upcoming, Completed, Cancelled
  String _apptSearch = '';
  String _rxFilter = 'All'; // All, OPD, IPD
  String _rxSearch = '';
  String _reportFilter = 'All'; // All, Lab Reports, Documents, Discharge Summaries
  String _reportSearch = '';

  final Set<String> _expandedReportKeys = {};
  final Set<String> _expandedApptVitals = {};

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
      ]);

      final summary = results[0] as Map<String, dynamic>;
      final appts = results[1] as List<Map<String, dynamic>>;
      final rxs = results[2] as List<Map<String, dynamic>>;
      final reportsData = results[3] as Map<String, dynamic>;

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
          (reportsData['lab_reports'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
        );
        _documents = List<Map<String, dynamic>>.from(
          (reportsData['documents'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
        );
        _dischargeSummaries = List<Map<String, dynamic>>.from(
          (reportsData['discharge_summaries'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)),
        );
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
      return DateFormat('dd MMM yyyy, hh:mm a').format(dt.isUtc ? dt.toLocal() : dt);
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
        body: Center(
          child: Text('Please access your assigned staff portal.'),
        ),
      );
    }

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppTheme.getBackgroundColor(context),
      drawer: isMobile ? Drawer(child: _buildSidebar(context, isMobile: true)) : null,
      body: SafeArea(
        child: Row(
          children: [
            if (!isMobile) _buildSidebar(context, isMobile: false),
            Expanded(
              child: Column(
                children: [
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
        final width = isMobile ? double.infinity : (effectiveCollapsed ? 76.0 : 265.0);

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
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: ClipRect(
            child: LayoutBuilder(
              builder: (context, box) {
                final showCollapsed = effectiveCollapsed || (!isMobile && box.maxWidth < 210);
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
                            color: AppTheme.getBorderColor(context).withValues(alpha: 0.6),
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
                                            errorBuilder: (_, _, _) => const Icon(
                                              Icons.local_hospital_rounded,
                                              color: AppTheme.primaryColor,
                                              size: 32,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          const Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment: CrossAxisAlignment.start,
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
                    Expanded(
                      child: ListView(
                        padding: EdgeInsets.symmetric(
                          horizontal: showCollapsed ? 4 : 0,
                          vertical: 10,
                        ),
                        children: [
                          _buildNavItem(0, Icons.dashboard_outlined, 'Overview', isMobile, showCollapsed),
                          _buildNavItem(1, Icons.calendar_month_outlined, 'Appointments', isMobile, showCollapsed),
                          _buildNavItem(2, Icons.medication_outlined, 'Prescriptions', isMobile, showCollapsed),
                          _buildNavItem(3, Icons.science_outlined, 'Reports & Lab', isMobile, showCollapsed),
                          _buildNavItem(4, Icons.person_outline, 'My Profile', isMobile, showCollapsed),
                        ],
                      ),
                    ),
                    if (showCollapsed && !isMobile)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(
                              color: AppTheme.getBorderColor(context).withValues(alpha: 0.6),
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
                            color: AppTheme.getBorderColor(context).withValues(alpha: 0.6),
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
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                IconButton(
                                  onPressed: () => LogoutHelper.showLogoutConfirmation(context, auth),
                                  tooltip: 'Logout',
                                  icon: const Icon(Icons.logout_rounded, size: 18, color: AppTheme.dangerColor),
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
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        user?.fullname ?? 'Patient',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: AppTheme.getTextPrimaryColor(context),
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
                                          color: AppTheme.getTextSecondaryColor(context),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => LogoutHelper.showLogoutConfirmation(context, auth),
                                  tooltip: 'Logout',
                                  icon: const Icon(Icons.logout_rounded, size: 18, color: AppTheme.dangerColor),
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

  Widget _buildNavItem(int index, IconData icon, String title, bool isMobile, bool isCollapsed) {
    final isSelected = _selectedIndex == index;
    final isDark = AppTheme.isDark(context);

    final widgetTile = Container(
      margin: EdgeInsets.symmetric(horizontal: isCollapsed ? 6 : 12, vertical: 3),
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
                      color: isSelected ? Colors.white : AppTheme.getTextSecondaryColor(context),
                    ),
                  )
                : Row(
                    children: [
                      Icon(
                        icon,
                        size: 20,
                        color: isSelected ? Colors.white : AppTheme.getTextSecondaryColor(context),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                            color: isSelected ? Colors.white : AppTheme.getTextPrimaryColor(context),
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
    final patientIdText = _patient['patient_id']?.toString() ??
        Provider.of<AuthProvider>(context, listen: false).user?.staffUniqueId ??
        '';

    return Container(
      margin: isMobile
          ? const EdgeInsets.fromLTRB(12, 12, 12, 4)
          : const EdgeInsets.fromLTRB(16, 16, 16, 4),
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 14 : 20, vertical: 12),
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
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.primaryColor),
          ),
          const AppTopBarActions(
            showClock: false,
            showSettings: true,
            showLanguageToggle: false,
          ),
          if (!isMobile) ...[
            const SizedBox(width: 10),
            const LiveClock(),
          ],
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
            const Icon(Icons.error_outline_rounded, size: 48, color: AppTheme.dangerColor),
            const SizedBox(height: 12),
            const Text(
              'Unable to load portal data',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? 'Please check your connection and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.getTextSecondaryColor(context), fontSize: 13),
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
    final completedLabReports = _labReports.where((r) => r['status'] == 'Completed').toList();
    final latestReport = completedLabReports.isNotEmpty
        ? completedLabReports.first
        : (_labReports.isNotEmpty ? _labReports.first : null);

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Welcome Banner
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(isMobile ? 18 : 22),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isMobile) ...[
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: Colors.white.withValues(alpha: 0.16),
                        child: Text(
                          name.isNotEmpty ? name[0].toUpperCase() : 'P',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Welcome, $name',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                _heroPill('ID: $displayId'),
                                if (age.isNotEmpty || gender.isNotEmpty)
                                  _heroPill([if (age.isNotEmpty) '$age yrs', if (gender.isNotEmpty) gender].join(' • ')),
                                if (bloodGroup.isNotEmpty) _heroPill('Blood: $bloodGroup'),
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
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: Colors.white.withValues(alpha: 0.16),
                        child: Text(
                          name.isNotEmpty ? name[0].toUpperCase() : 'P',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 21,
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
                              'Welcome, $name',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                _heroPill('ID: $displayId'),
                                if (age.isNotEmpty || gender.isNotEmpty)
                                  _heroPill([if (age.isNotEmpty) '$age yrs', if (gender.isNotEmpty) gender].join(' • ')),
                                if (bloodGroup.isNotEmpty) _heroPill('Blood: $bloodGroup'),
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
                        if (_patient['bp_systolic'] != null && _patient['bp_diastolic'] != null)
                          _vitalCard(
                            'Blood Pressure',
                            '${_patient['bp_systolic']}/${_patient['bp_diastolic']} mmHg',
                            Icons.monitor_heart_outlined,
                          ),
                        if (_patient['temp'] != null)
                          _vitalCard(
                            'Temperature',
                            '${_patient['temp']} °F',
                            Icons.thermostat_outlined,
                          ),
                        if (_patient['sugar'] != null)
                          _vitalCard(
                            'Blood Sugar',
                            '${_patient['sugar']} mg/dL',
                            Icons.water_drop_outlined,
                          ),
                        if (_patient['weight'] != null)
                          _vitalCard(
                            'Weight',
                            '${_patient['weight']} kg',
                            Icons.monitor_weight_outlined,
                          ),
                      ];
                      final cols = constraints.maxWidth > 680
                          ? vitalCards.length.clamp(1, 4)
                          : constraints.maxWidth > 360
                              ? 2
                              : 1;
                      const spacing = 12.0;
                      final cardWidth = (constraints.maxWidth - (spacing * (cols - 1))) / cols;
                      return Wrap(
                        spacing: spacing,
                        runSpacing: spacing,
                        children: vitalCards
                            .map((card) => SizedBox(width: cardWidth, child: card))
                            .toList(),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Summary KPI Grid
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth > 820
                  ? 4
                  : constraints.maxWidth > 500
                      ? 2
                      : 1;
              const spacing = 12.0;
              final cardWidth = (constraints.maxWidth - (spacing * (cols - 1))) / cols;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  SizedBox(
                    width: cardWidth,
                    child: _buildKpiCard(
                      'Upcoming Visits',
                      '${_stats['upcoming_appointments'] ?? upcomingAppts.length}',
                      Icons.event_available_outlined,
                      const Color(0xFF0284C7),
                      () => _changePage(1),
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: _buildKpiCard(
                      'Total\nAppointments',
                      '${_stats['total_appointments'] ?? _appointments.length}',
                      Icons.calendar_today_outlined,
                      AppTheme.primaryColor,
                      () => _changePage(1),
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: _buildKpiCard(
                      'Prescriptions',
                      '${_stats['total_prescriptions'] ?? _prescriptions.length}',
                      Icons.medication_liquid_outlined,
                      const Color(0xFF059669),
                      () => _changePage(2),
                    ),
                  ),
                  SizedBox(
                    width: cardWidth,
                    child: _buildKpiCard(
                      'Completed\nReports',
                      '${(_stats['completed_reports'] ?? _labReports.where((r) => r['status'] == 'Completed').length) + _documents.length + _dischargeSummaries.length}',
                      Icons.assignment_turned_in_outlined,
                      const Color(0xFF7C3AED),
                      () => _changePage(3),
                    ),
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 18),

          // Quick Previews
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCols = constraints.maxWidth > 860;
              final left = _buildOverviewSectionCard(
                title: 'Next Appointment',
                icon: Icons.calendar_today_outlined,
                actionLabel: 'View All',
                onAction: () => _changePage(1),
                child: nextAppt != null
                    ? _buildAppointmentCompactPreview(nextAppt)
                    : _emptyMiniState(
                        'No upcoming appointments scheduled. Please contact Front Desk to schedule an appointment.',
                        icon: Icons.event_available_outlined,
                        iconColor: const Color(0xFF0284C7),
                      ),
              );

              final right = _buildOverviewSectionCard(
                title: 'Latest Prescription',
                icon: Icons.receipt_long_outlined,
                actionLabel: 'View All',
                onAction: () => _changePage(2),
                child: latestRx != null
                    ? _buildRxCompactPreview(latestRx)
                    : _emptyMiniState(
                        'No prescriptions recorded yet.',
                        icon: Icons.medication_outlined,
                        iconColor: const Color(0xFF059669),
                      ),
              );

              if (twoCols) {
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: left),
                      const SizedBox(width: 16),
                      Expanded(child: right),
                    ],
                  ),
                );
              }
              return Column(
                children: [
                  left,
                  const SizedBox(height: 16),
                  right,
                ],
              );
            },
          ),

          const SizedBox(height: 16),

          _buildOverviewSectionCard(
            title: 'Recent Lab Report',
            icon: Icons.science_outlined,
            actionLabel: 'All Reports',
            onAction: () => _changePage(3),
            child: latestReport != null
                ? _buildLabReportCompactPreview(latestReport)
                : _emptyMiniState(
                    'No lab test reports available yet.',
                    icon: Icons.science_outlined,
                    iconColor: const Color(0xFF9333EA),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveIpdBadge({bool fullWidth = false}) {
    return Container(
      width: fullWidth ? double.infinity : null,
      constraints: fullWidth ? null : const BoxConstraints(maxWidth: 320),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
        children: [
          const Icon(Icons.local_hotel_outlined, color: Colors.white, size: 18),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Active IPD Admission',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_activeAdmission!['ward_type'] ?? 'Ward'} • Bed ${_activeAdmission!['bed_number'] ?? '--'} • Dr. ${_activeAdmission!['doctor_name'] ?? '--'}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroPill(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _vitalCard(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              Icon(icon, size: 15, color: Colors.white.withValues(alpha: 0.85)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15.5,
              fontWeight: FontWeight.bold,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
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

  Widget _buildKpiCard(
    String label,
    String value,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        constraints: const BoxConstraints(minHeight: 82),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.getTextPrimaryColor(context),
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.getTextSecondaryColor(context),
                      fontWeight: FontWeight.w500,
                      height: 1.2,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: AppTheme.getTextSecondaryColor(context)),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewSectionCard({
    required String title,
    required IconData icon,
    required String actionLabel,
    required VoidCallback onAction,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF0A4D68), size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.getTextPrimaryColor(context),
                  ),
                ),
              ),
              InkWell(
                onTap: onAction,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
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
          Divider(height: 20, color: AppTheme.getBorderColor(context)),
          child,
        ],
      ),
    );
  }

  Widget _emptyMiniState(
    String msg, {
    IconData? icon,
    Color? iconColor,
    String? ctaLabel,
    VoidCallback? onCta,
  }) {
    final badgeColor = iconColor ?? AppTheme.primaryColor;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: badgeColor, size: 20),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              msg,
              style: TextStyle(
                color: AppTheme.getTextSecondaryColor(context),
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ),
          if (ctaLabel != null && onCta != null) ...[
            const SizedBox(width: 10),
            ElevatedButton.icon(
              onPressed: onCta,
              icon: const Icon(Icons.add, size: 16),
              label: Text(ctaLabel),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
              ),
            ),
          ],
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Dr. $doc',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: AppTheme.getTextPrimaryColor(context),
                ),
              ),
            ),
            _statusChip(status),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '$dept • $dateStr at $timeStr',
          style: TextStyle(color: AppTheme.getTextSecondaryColor(context), fontSize: 13),
        ),
        if (a['token_number'] != null) ...[
          const SizedBox(height: 6),
          Text(
            'Token #${a['token_number']}',
            style: const TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.w700, fontSize: 12.5),
          ),
        ],
      ],
    );
  }

  Widget _buildRxCompactPreview(Map<String, dynamic> rx) {
    final items = (rx['items'] as List? ?? []);
    final doc = rx['doctor_name']?.toString() ?? 'Doctor';
    final diagnosis = rx['diagnosis']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Dr. $doc • ${rx['source'] ?? 'OPD'}',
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
        const SizedBox(height: 4),
        Text(
          '${_formatDate(rx['prescribed_date'])} • ${items.length} medicine(s)${diagnosis.isNotEmpty ? ' • $diagnosis' : ''}',
          style: TextStyle(color: AppTheme.getTextSecondaryColor(context), fontSize: 12.5, height: 1.35),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: items.take(3).map((m) {
            final med = m is Map ? m : <String, dynamic>{};
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFE0F2FE),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${med['name'] ?? ''} ${med['dosage'] ?? ''}'.trim(),
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Color(0xFF0369A1),
                  fontWeight: FontWeight.w600,
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildLabReportCompactPreview(Map<String, dynamic> r) {
    final testName = r['test_name']?.toString() ?? 'Lab Test';
    final status = r['status']?.toString() ?? 'Pending';
    final doc = r['doctor_name']?.toString() ?? '';
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFF3E8FF),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Icons.biotech_outlined,
            color: Color(0xFF9333EA),
            size: 22,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                testName,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14.5,
                  color: AppTheme.getTextPrimaryColor(context),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Ordered ${_formatDate(r['created_at'])}${doc.isNotEmpty ? ' • Dr. $doc' : ''}',
                style: TextStyle(color: AppTheme.getTextSecondaryColor(context), fontSize: 12.5),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        _statusChip(status),
      ],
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

  Widget _buildAppointmentsTab(bool isMobile) {
    final filtered = _appointments.where((a) {
      final status = (a['status'] ?? '').toString();
      if (_apptFilter == 'Upcoming' && !_isUpcomingAppointment(a)) return false;
      if (_apptFilter == 'Completed' && status.toLowerCase() != 'completed') return false;
      if (_apptFilter == 'Cancelled' && status.toLowerCase() != 'cancelled') return false;

      if (_apptSearch.trim().isNotEmpty) {
        final q = _apptSearch.trim().toLowerCase();
        final doc = (a['doctor_name'] ?? '').toString().toLowerCase();
        final dept = (a['department'] ?? '').toString().toLowerCase();
        final reason = (a['reason_for_visit'] ?? '').toString().toLowerCase();
        if (!doc.contains(q) && !dept.contains(q) && !reason.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      children: [
        _buildFilterToolbar(
          isMobile: isMobile,
          searchHint: 'Search by doctor, department, or reason...',
          onSearchChanged: (v) => setState(() => _apptSearch = v),
          filters: const ['All', 'Upcoming', 'Completed', 'Cancelled'],
          selectedFilter: _apptFilter,
          onFilterSelected: (f) => setState(() => _apptFilter = f),
        ),
        const SizedBox(height: 16),
        if (filtered.isEmpty)
          _buildEmptyTabCard(
            Icons.event_busy_rounded,
            'No appointments found',
            'Your booked and past clinic visits will appear here.',
          )
        else
          ...filtered.map((a) => _buildAppointmentCard(a)),
      ],
    );
  }

  Widget _buildAppointmentCard(Map<String, dynamic> a) {
    final idStr = a['id']?.toString() ?? '';
    final isExpanded = _expandedApptVitals.contains(idStr);
    final status = a['status']?.toString() ?? 'Confirmed';
    final doc = a['doctor_name']?.toString() ?? 'Doctor';
    final dept = a['department']?.toString() ?? 'General';
    final dateStr = _formatDate(a['appointment_date']);
    final timeStr = a['appointment_time']?.toString() ?? '--';
    final token = a['token_number'];
    final paymentStatus = a['payment_status']?.toString() ?? 'Unpaid';
    final reason = a['reason_for_visit']?.toString() ?? '';
    final diagnosis = a['diagnosis']?.toString() ?? '';

    final hasVisitVitals = a['blood_pressure_systolic'] != null ||
        a['temperature'] != null ||
        a['pulse'] != null ||
        a['spo2'] != null ||
        a['sugar_level'] != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.getBorderColor(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.medical_services_outlined, color: AppTheme.primaryColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dr. $doc',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.getTextPrimaryColor(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$dept • ${a['appointment_type'] ?? 'Routine'}',
                      style: TextStyle(fontSize: 12.5, color: AppTheme.getTextSecondaryColor(context)),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _statusChip(status),
                  const SizedBox(height: 4),
                  _statusChip(paymentStatus, subtle: true),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _iconMeta(Icons.calendar_today_outlined, dateStr),
              _iconMeta(Icons.access_time_outlined, timeStr),
              if (token != null) _iconMeta(Icons.confirmation_number_outlined, 'Token #$token'),
              if (a['triage_priority'] != null) _iconMeta(Icons.flag_outlined, a['triage_priority'].toString()),
            ],
          ),
          if (reason.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Reason: $reason',
              style: TextStyle(fontSize: 13, color: AppTheme.getTextPrimaryColor(context)),
            ),
          ],
          if (diagnosis.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Diagnosis: $diagnosis',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.primaryColor),
            ),
          ],
          if (status.toLowerCase() == 'cancelled' && (a['cancellation_reason'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Cancellation Reason: ${a['cancellation_reason']}',
              style: const TextStyle(fontSize: 12.5, color: AppTheme.dangerColor),
            ),
          ],
          if (hasVisitVitals || (a['plan'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 10),
            InkWell(
              onTap: () {
                setState(() {
                  if (isExpanded) {
                    _expandedApptVitals.remove(idStr);
                  } else {
                    _expandedApptVitals.add(idStr);
                  }
                });
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    color: AppTheme.primaryColor,
                    size: 18,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isExpanded ? 'Hide Visit Vitals & Notes' : 'Show Visit Vitals & Notes',
                    style: const TextStyle(
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            if (isExpanded) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.isDark(context) ? AppTheme.darkSurfaceColor : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.getBorderColor(context)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hasVisitVitals)
                      Wrap(
                        spacing: 14,
                        runSpacing: 8,
                        children: [
                          if (a['blood_pressure_systolic'] != null && a['blood_pressure_diastolic'] != null)
                            _iconMeta(Icons.favorite_outline, 'BP: ${a['blood_pressure_systolic']}/${a['blood_pressure_diastolic']} mmHg'),
                          if (a['temperature'] != null)
                            _iconMeta(Icons.thermostat_outlined, 'Temp: ${a['temperature']} °F'),
                          if (a['pulse'] != null)
                            _iconMeta(Icons.monitor_heart_outlined, 'Pulse: ${a['pulse']} bpm'),
                          if (a['spo2'] != null)
                            _iconMeta(Icons.air_outlined, 'SpO2: ${a['spo2']}%'),
                          if (a['sugar_level'] != null)
                            _iconMeta(Icons.bloodtype_outlined, 'Sugar: ${a['sugar_level']} mg/dL'),
                        ],
                      ),
                    if ((a['plan'] ?? '').toString().isNotEmpty) ...[
                      if (hasVisitVitals) const SizedBox(height: 8),
                      Text(
                        'Doctor Plan: ${a['plan']}',
                        style: TextStyle(fontSize: 12.5, color: AppTheme.getTextPrimaryColor(context)),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  // ===========================================================================
  // TAB 2: PRESCRIPTIONS
  // ===========================================================================
  Widget _buildPrescriptionsTab(bool isMobile) {
    final filtered = _prescriptions.where((rx) {
      final src = (rx['source'] ?? 'OPD').toString();
      if (_rxFilter != 'All' && src != _rxFilter) return false;
      if (_rxSearch.trim().isNotEmpty) {
        final q = _rxSearch.trim().toLowerCase();
        final doc = (rx['doctor_name'] ?? '').toString().toLowerCase();
        final diag = (rx['diagnosis'] ?? '').toString().toLowerCase();
        final meds = (rx['items'] as List? ?? [])
            .map((m) => (m is Map ? m['name'] : '').toString().toLowerCase())
            .join(' ');
        if (!doc.contains(q) && !diag.contains(q) && !meds.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      children: [
        _buildFilterToolbar(
          isMobile: isMobile,
          searchHint: 'Search by medicine name, doctor, or diagnosis...',
          onSearchChanged: (v) => setState(() => _rxSearch = v),
          filters: const ['All', 'OPD', 'IPD'],
          selectedFilter: _rxFilter,
          onFilterSelected: (f) => setState(() => _rxFilter = f),
        ),
        const SizedBox(height: 16),
        if (filtered.isEmpty)
          _buildEmptyTabCard(
            Icons.medication_outlined,
            'No prescriptions found',
            'Doctor-prescribed outpatient and inpatient medications will appear here.',
          )
        else
          ...filtered.map((rx) => _buildPrescriptionCard(rx)),
      ],
    );
  }

  Widget _buildPrescriptionCard(Map<String, dynamic> rx) {
    final items = (rx['items'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final source = rx['source']?.toString() ?? 'OPD';
    final doc = rx['doctor_name']?.toString() ?? 'Doctor';
    final dept = rx['department']?.toString() ?? '';
    final diagnosis = rx['diagnosis']?.toString() ?? '';
    final notes = rx['notes']?.toString() ?? '';
    final plan = rx['plan']?.toString() ?? '';
    final pharmacyStatus = rx['pharmacy_status']?.toString() ?? 'Pending';
    final invNo = rx['invoice_number']?.toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: (source == 'IPD' ? const Color(0xFF7C3AED) : AppTheme.primaryColor).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  source,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 11.5,
                    color: source == 'IPD' ? const Color(0xFF7C3AED) : AppTheme.primaryColor,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dr. $doc',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: AppTheme.getTextPrimaryColor(context),
                      ),
                    ),
                    Text(
                      '${_formatDate(rx['prescribed_date'])}${dept.isNotEmpty ? ' • $dept' : ''}',
                      style: TextStyle(fontSize: 12, color: AppTheme.getTextSecondaryColor(context)),
                    ),
                  ],
                ),
              ),
              _statusChip(pharmacyStatus),
            ],
          ),
          if (diagnosis.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Diagnosis: $diagnosis',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.getTextPrimaryColor(context),
              ),
            ),
          ],
          const SizedBox(height: 12),
          // Medications list
          Container(
            decoration: BoxDecoration(
              color: AppTheme.isDark(context) ? AppTheme.darkSurfaceColor : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.getBorderColor(context)),
            ),
            child: Column(
              children: [
                for (int i = 0; i < items.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: AppTheme.getBorderColor(context)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.medication_rounded, size: 18, color: AppTheme.primaryColor),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                items[i]['name']?.toString() ?? 'Medicine',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13.5,
                                  color: AppTheme.getTextPrimaryColor(context),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 10,
                                runSpacing: 4,
                                children: [
                                  if ((items[i]['dosage'] ?? '').toString().isNotEmpty)
                                    _medSpecChip('Dose: ${items[i]['dosage']}'),
                                  if ((items[i]['frequency'] ?? '').toString().isNotEmpty)
                                    _medSpecChip('Freq: ${items[i]['frequency']}'),
                                  if ((items[i]['duration'] ?? '').toString().isNotEmpty)
                                    _medSpecChip('Duration: ${items[i]['duration']}'),
                                  if ((items[i]['route'] ?? '').toString().isNotEmpty)
                                    _medSpecChip('Route: ${items[i]['route']}'),
                                ],
                              ),
                              if ((items[i]['instructions'] ?? '').toString().isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Instructions: ${items[i]['instructions']}',
                                  style: TextStyle(fontSize: 12, color: AppTheme.getTextSecondaryColor(context)),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (notes.isNotEmpty || plan.isNotEmpty || invNo != null) ...[
            const SizedBox(height: 10),
            if (plan.isNotEmpty)
              Text('Plan / Advice: $plan', style: TextStyle(fontSize: 12.5, color: AppTheme.getTextSecondaryColor(context))),
            if (notes.isNotEmpty)
              Text('Notes: $notes', style: TextStyle(fontSize: 12.5, color: AppTheme.getTextSecondaryColor(context))),
            if (invNo != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Pharmacy Bill: $invNo (${rx['invoice_payment_status'] ?? 'Unpaid'})',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF059669)),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _medSpecChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.primaryColor),
      ),
    );
  }

  // ===========================================================================
  // TAB 3: REPORTS & DOCUMENTS
  // ===========================================================================
  Widget _buildReportsTab(bool isMobile) {
    final q = _reportSearch.trim().toLowerCase();

    final filteredLabs = (_reportFilter == 'All' || _reportFilter == 'Lab Reports')
        ? _labReports.where((r) {
            if (q.isEmpty) return true;
            return (r['test_name'] ?? '').toString().toLowerCase().contains(q) ||
                (r['doctor_name'] ?? '').toString().toLowerCase().contains(q) ||
                (r['status'] ?? '').toString().toLowerCase().contains(q);
          }).toList()
        : <Map<String, dynamic>>[];

    final filteredDocs = (_reportFilter == 'All' || _reportFilter == 'Documents')
        ? _documents.where((d) {
            if (q.isEmpty) return true;
            return (d['title'] ?? '').toString().toLowerCase().contains(q) ||
                (d['file_name'] ?? '').toString().toLowerCase().contains(q) ||
                (d['doctor_name'] ?? '').toString().toLowerCase().contains(q);
          }).toList()
        : <Map<String, dynamic>>[];

    final filteredDischarge = (_reportFilter == 'All' || _reportFilter == 'Discharge Summaries')
        ? _dischargeSummaries.where((s) {
            if (q.isEmpty) return true;
            return (s['diagnosis'] ?? '').toString().toLowerCase().contains(q) ||
                (s['doctor_name'] ?? '').toString().toLowerCase().contains(q) ||
                (s['admission_number'] ?? '').toString().toLowerCase().contains(q);
          }).toList()
        : <Map<String, dynamic>>[];

    final hasAny = filteredLabs.isNotEmpty || filteredDocs.isNotEmpty || filteredDischarge.isNotEmpty;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      children: [
        _buildFilterToolbar(
          isMobile: isMobile,
          searchHint: 'Search lab test, document, or doctor...',
          onSearchChanged: (v) => setState(() => _reportSearch = v),
          filters: const ['All', 'Lab Reports', 'Documents', 'Discharge Summaries'],
          selectedFilter: _reportFilter,
          onFilterSelected: (f) => setState(() => _reportFilter = f),
        ),
        const SizedBox(height: 16),
        if (!hasAny)
          _buildEmptyTabCard(
            Icons.science_outlined,
            'No reports or medical documents found',
            'Your lab test results, uploaded medical files, and discharge summaries will appear here.',
          )
        else ...[
          if (filteredLabs.isNotEmpty) ...[
            _sectionSubheading('Laboratory Reports (${filteredLabs.length})'),
            const SizedBox(height: 10),
            ...filteredLabs.map((r) => _buildLabReportCard(r)),
          ],
          if (filteredDocs.isNotEmpty) ...[
            const SizedBox(height: 12),
            _sectionSubheading('Attached Medical Documents (${filteredDocs.length})'),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.getCardColor(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.getBorderColor(context)),
              ),
              child: ConsultationDocumentsView(documents: filteredDocs),
            ),
          ],
          if (filteredDischarge.isNotEmpty) ...[
            const SizedBox(height: 16),
            _sectionSubheading('IPD Discharge Summaries (${filteredDischarge.length})'),
            const SizedBox(height: 10),
            ...filteredDischarge.map((s) => _buildDischargeSummaryCard(s)),
          ],
        ],
      ],
    );
  }

  Widget _sectionSubheading(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.bold,
        color: AppTheme.getTextPrimaryColor(context),
      ),
    );
  }

  Widget _buildLabReportCard(Map<String, dynamic> req) {
    final keyStr = 'lab-${req['id']}';
    final isExpanded = _expandedReportKeys.contains(keyStr);
    final status = req['status']?.toString() ?? 'Pending';
    final isCompleted = status == 'Completed';
    final attachmentUrl = req['attachment_url']?.toString().trim() ?? '';

    List<Map<String, dynamic>> resultsList = [];
    final rawResults = req['result_details'];
    if (rawResults is List) {
      resultsList = rawResults.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    } else if (rawResults is String && rawResults.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawResults);
        if (decoded is List) {
          resultsList = decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        }
      } catch (_) {}
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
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
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: (isCompleted ? const Color(0xFF16A34A) : AppTheme.warningColor).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isCompleted ? Icons.task_alt_rounded : Icons.hourglass_top_rounded,
                  color: isCompleted ? const Color(0xFF16A34A) : AppTheme.warningColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      req['test_name']?.toString() ?? 'Lab Test',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: AppTheme.getTextPrimaryColor(context),
                      ),
                    ),
                    Text(
                      '${req['order_source'] ?? 'OPD'}${(req['doctor_name'] ?? '').toString().isNotEmpty ? ' • Dr. ${req['doctor_name']}' : ''} • ${_formatDate(req['created_at'])}',
                      style: TextStyle(fontSize: 12, color: AppTheme.getTextSecondaryColor(context)),
                    ),
                  ],
                ),
              ),
              _statusChip(status),
            ],
          ),
          if (isCompleted) ...[
            if ((req['remarks'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Remarks: ${req['remarks']}',
                style: TextStyle(fontSize: 12.5, color: AppTheme.getTextSecondaryColor(context)),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                if (resultsList.isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        if (isExpanded) {
                          _expandedReportKeys.remove(keyStr);
                        } else {
                          _expandedReportKeys.add(keyStr);
                        }
                      });
                    },
                    icon: Icon(isExpanded ? Icons.expand_less_rounded : Icons.table_chart_outlined, size: 16),
                    label: Text(isExpanded ? 'Hide Parameters' : 'View Results (${resultsList.length})'),
                  ),
                if (_isExternalReportUrl(attachmentUrl))
                  ElevatedButton.icon(
                    onPressed: () {
                      showDocumentViewer(
                        context,
                        attachmentUrl,
                        '${req['test_name'] ?? 'Lab'} Report',
                      );
                    },
                    icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                    label: const Text('Open Report File'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                    ),
                  )
                else if (resultsList.isNotEmpty || attachmentUrl.isNotEmpty)
                  ElevatedButton.icon(
                    onPressed: () => _showLabReportDialog(req, resultsList, attachmentUrl),
                    icon: const Icon(Icons.description_outlined, size: 16),
                    label: const Text('View Report'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                    ),
                  ),
              ],
            ),
            if (isExpanded && resultsList.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: AppTheme.isDark(context) ? AppTheme.darkSurfaceColor : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.getBorderColor(context)),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columnSpacing: 20,
                  headingRowHeight: 38,
                  dataRowMinHeight: 36,
                  dataRowMaxHeight: 46,
                  columns: const [
                    DataColumn(label: Text('Parameter', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    DataColumn(label: Text('Result', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    DataColumn(label: Text('Unit', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    DataColumn(label: Text('Reference Range', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                    DataColumn(label: Text('Flag', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                  ],
                  rows: resultsList.map((row) {
                    final flag = (row['status'] ?? row['flag'] ?? 'Normal').toString();
                    final isAbnormal = flag.toLowerCase() == 'high' ||
                        flag.toLowerCase() == 'low' ||
                        flag.toLowerCase() == 'critical' ||
                        flag.toLowerCase() == 'abnormal';
                    return DataRow(
                      cells: [
                        DataCell(Text((row['parameter'] ?? row['name'] ?? '--').toString(), style: const TextStyle(fontSize: 12.5))),
                        DataCell(Text(
                          (row['value'] ?? row['result'] ?? '--').toString(),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: isAbnormal ? AppTheme.dangerColor : null,
                          ),
                        )),
                        DataCell(Text((row['unit'] ?? '').toString(), style: const TextStyle(fontSize: 12))),
                        DataCell(Text((row['reference_range'] ?? row['normal_range'] ?? row['range'] ?? '--').toString(), style: const TextStyle(fontSize: 12))),
                        DataCell(_statusChip(flag, subtle: true)),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
            ],
          ] else ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.warningColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.warningColor.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.schedule_rounded, size: 16, color: Color(0xFFD97706)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      status == 'Sample Collected'
                          ? 'Sample collected and processing in laboratory. Your verified report will be available once the test is completed.'
                          : 'Sample collection pending. Your report will be available once the test is completed.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.getTextSecondaryColor(context),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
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
        lower.startsWith('/api/') ||
        lower.startsWith('data:');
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
    final completedAt = req['actual_completion_at'] ?? req['updated_at'] ?? req['created_at'];

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: Container(
          width: 680,
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.85),
          color: AppTheme.getCardColor(ctx),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Report Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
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
                          color: AppTheme.isDark(ctx) ? AppTheme.darkSurfaceColor : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.getBorderColor(ctx)),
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
                                    style: TextStyle(fontSize: 12.5, color: AppTheme.getTextSecondaryColor(ctx)),
                                  ),
                                ),
                                Text(
                                  'Date: ${_formatDateTime(completedAt)}',
                                  style: TextStyle(fontSize: 12, color: AppTheme.getTextSecondaryColor(ctx)),
                                ),
                              ],
                            ),
                            if (techName.isNotEmpty || machineName.isNotEmpty || attachmentUrl.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  [
                                    if (techName.isNotEmpty) 'Technician: $techName',
                                    if (machineName.isNotEmpty) 'Analyzer: $machineName',
                                    if (attachmentUrl.isNotEmpty) 'Ref: $attachmentUrl',
                                  ].join(' • '),
                                  style: TextStyle(fontSize: 11.5, color: AppTheme.getTextSecondaryColor(ctx)),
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
                          style: TextStyle(fontSize: 13, color: AppTheme.getTextSecondaryColor(ctx)),
                        )
                      else
                        Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppTheme.getBorderColor(ctx)),
                          ),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: DataTable(
                              columnSpacing: 22,
                              columns: const [
                                DataColumn(label: Text('Parameter', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5))),
                                DataColumn(label: Text('Result', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5))),
                                DataColumn(label: Text('Unit', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5))),
                                DataColumn(label: Text('Reference Range', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5))),
                                DataColumn(label: Text('Flag', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5))),
                              ],
                              rows: resultsList.map((row) {
                                final flag = (row['status'] ?? row['flag'] ?? 'Normal').toString();
                                final isAbnormal = flag.toLowerCase() == 'high' ||
                                    flag.toLowerCase() == 'low' ||
                                    flag.toLowerCase() == 'critical' ||
                                    flag.toLowerCase() == 'abnormal';
                                return DataRow(
                                  cells: [
                                    DataCell(Text((row['parameter'] ?? row['name'] ?? '--').toString())),
                                    DataCell(Text(
                                      (row['value'] ?? row['result'] ?? '--').toString(),
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: isAbnormal ? AppTheme.dangerColor : null,
                                      ),
                                    )),
                                    DataCell(Text((row['unit'] ?? '').toString())),
                                    DataCell(Text((row['reference_range'] ?? row['normal_range'] ?? row['range'] ?? '--').toString())),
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
                          style: TextStyle(fontSize: 13, color: AppTheme.getTextSecondaryColor(ctx)),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: AppTheme.getBorderColor(ctx))),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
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

  Widget _buildDischargeSummaryCard(Map<String, dynamic> s) {
    final structured = s['structured_discharge_data'] is Map
        ? Map<String, dynamic>.from(s['structured_discharge_data'] as Map)
        : <String, dynamic>{};
    final clinical = structured['clinical_summary'] is Map
        ? Map<String, dynamic>.from(structured['clinical_summary'] as Map)
        : <String, dynamic>{};

    final diagnosis = (s['diagnosis'] ?? clinical['final_diagnosis'] ?? '').toString().trim();
    final treatmentSummary =
        (s['treatment_summary'] ?? clinical['treatment_summary'] ?? s['discharge_summary'] ?? '')
            .toString()
            .trim();
    final medicationPlan =
        (s['medication_plan'] ?? clinical['medication_plan'] ?? '').toString().trim();
    final instructions =
        (s['discharge_instructions'] ?? clinical['discharge_instructions'] ?? '').toString().trim();
    final rawFollowUp = (s['follow_up_date'] ?? clinical['follow_up_date'] ?? '').toString().trim();
    final followUpText = rawFollowUp.isNotEmpty ? _formatDate(rawFollowUp, fallback: rawFollowUp) : '';

    final hydratedAdmission = <String, dynamic>{
      ...s,
      'patient_name': _patient['name'] ?? 'Patient',
      'patient_display_id': _patient['patient_id'] ?? _patient['id'],
      'patient_age': _patient['age'],
      'patient_gender': _patient['gender'],
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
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
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.summarize_outlined, color: AppTheme.primaryColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Discharge Summary • ${s['admission_number'] ?? 'IPD-${s['id']}'}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: AppTheme.getTextPrimaryColor(context),
                      ),
                    ),
                    Text(
                      'Dr. ${s['doctor_name'] ?? '--'} • ${s['ward_type'] ?? 'Ward'} (Bed ${s['bed_number'] ?? '--'})',
                      style: TextStyle(fontSize: 12.5, color: AppTheme.getTextSecondaryColor(context)),
                    ),
                  ],
                ),
              ),
              _statusChip('Discharged'),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              _iconMeta(Icons.login_rounded, 'Admitted: ${_formatDateTime(s['admission_date'])}'),
              _iconMeta(Icons.logout_rounded, 'Discharged: ${_formatDateTime(s['discharge_date'])}'),
              if (followUpText.isNotEmpty)
                _iconMeta(Icons.event_repeat_rounded, 'Follow-up: $followUpText'),
            ],
          ),
          if (diagnosis.isNotEmpty || treatmentSummary.isNotEmpty || medicationPlan.isNotEmpty || instructions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.isDark(context) ? AppTheme.darkSurfaceColor : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.getBorderColor(context)),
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
                  if (instructions.isNotEmpty)
                    _dischargeInfoRow('Discharge Advice', instructions, isLast: true),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () {
              DischargeSummaryPreviewDialog.show(
                context,
                admission: hydratedAdmission,
                finalDiagnosis: diagnosis,
                treatmentSummary: treatmentSummary,
                medicationPlan: medicationPlan,
                dischargeInstructions: instructions.isNotEmpty ? instructions : null,
                followUpDate: followUpText.isNotEmpty ? followUpText : null,
              );
            },
            icon: const Icon(Icons.description_outlined, size: 16),
            label: const Text('View Full Discharge Summary'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _dischargeInfoRow(String label, String value, {bool isLast = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 8),
      child: Column(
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

  // ===========================================================================
  // TAB 4: PROFILE
  // ===========================================================================
  Widget _buildProfileTab(bool isMobile) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.getCardColor(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.getBorderColor(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: AppTheme.primaryColor,
                    child: Text(
                      (_patient['name']?.toString().isNotEmpty ?? false)
                          ? _patient['name'].toString()[0].toUpperCase()
                          : 'P',
                      style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _patient['name']?.toString() ?? 'Patient',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.getTextPrimaryColor(context),
                          ),
                        ),
                        Text(
                          'Patient ID: ${_patient['patient_id'] ?? '--'}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 28),
              _profileRow('Mobile Number', _patient['phone']?.toString()),
              _profileRow('Email Address', _patient['email']?.toString()),
              _profileRow('Date of Birth', _patient['dob']?.toString()),
              _profileRow('Age / Gender', [
                if ((_patient['age'] ?? '').toString().isNotEmpty) '${_patient['age']} years',
                if ((_patient['gender'] ?? '').toString().isNotEmpty) _patient['gender'].toString(),
              ].join(' • ')),
              _profileRow('Blood Group', _patient['blood_group']?.toString()),
              _profileRow('Address', [
                _patient['address'],
                _patient['address_line_2'],
                _patient['district'],
                _patient['pincode'],
              ].where((v) => v != null && v.toString().trim().isNotEmpty).join(', ')),
              _profileRow('Allergies', _patient['allergies']?.toString()),
              _profileRow('Chronic Conditions', _patient['chronic_conditions']?.toString()),
              _profileRow('Emergency Contact', [
                _patient['emergency_contact_name'],
                if ((_patient['emergency_contact_relation'] ?? '').toString().isNotEmpty)
                  '(${_patient['emergency_contact_relation']})',
                _patient['emergency_contact_phone'],
              ].where((v) => v != null && v.toString().trim().isNotEmpty).join(' ')),
            ],
          ),
        ),
      ],
    );
  }

  Widget _profileRow(String label, String? value) {
    final display = (value == null || value.trim().isEmpty) ? '--' : value.trim();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 150,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.getTextSecondaryColor(context),
              ),
            ),
          ),
          Expanded(
            child: Text(
              display,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: AppTheme.getTextPrimaryColor(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // SHARED UI HELPERS
  // ===========================================================================
  Widget _buildFilterToolbar({
    required bool isMobile,
    required String searchHint,
    required ValueChanged<String> onSearchChanged,
    required List<String> filters,
    required String selectedFilter,
    required ValueChanged<String> onFilterSelected,
    Widget? trailing,
  }) {
    final searchField = TextField(
      onChanged: onSearchChanged,
      decoration: InputDecoration(
        hintText: searchHint,
        prefixIcon: const Icon(Icons.search_rounded, size: 20),
        isDense: true,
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
      ),
    );

    final chips = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: filters.map((f) {
        final isSel = selectedFilter == f;
        return ChoiceChip(
          label: Text(
            f,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: isSel ? Colors.white : AppTheme.getTextPrimaryColor(context),
            ),
          ),
          selected: isSel,
          selectedColor: AppTheme.primaryColor,
          backgroundColor: AppTheme.getCardColor(context),
          onSelected: (_) => onFilterSelected(f),
        );
      }).toList(),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isMobile) ...[
          searchField,
          if (trailing != null) ...[const SizedBox(height: 10), trailing],
        ] else
          Row(
            children: [
              Expanded(child: searchField),
              if (trailing != null) ...[const SizedBox(width: 12), trailing],
            ],
          ),
        const SizedBox(height: 10),
        chips,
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
          Icon(icon, size: 46, color: AppTheme.getTextSecondaryColor(context).withValues(alpha: 0.6)),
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
            style: TextStyle(fontSize: 13, color: AppTheme.getTextSecondaryColor(context)),
          ),
        ],
      ),
    );
  }

  Widget _iconMeta(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppTheme.getTextSecondaryColor(context)),
        const SizedBox(width: 5),
        Text(
          text,
          style: TextStyle(fontSize: 12.5, color: AppTheme.getTextSecondaryColor(context)),
        ),
      ],
    );
  }

  Widget _statusChip(String status, {bool subtle = false}) {
    final lower = status.toLowerCase();
    Color color = AppTheme.primaryColor;
    if (lower == 'completed' || lower == 'dispensed' || lower == 'paid' || lower == 'normal') {
      color = const Color(0xFF16A34A);
    } else if (lower == 'cancelled' || lower == 'high' || lower == 'low' || lower == 'critical' || lower == 'abnormal') {
      color = AppTheme.dangerColor;
    } else if (lower == 'pending' || lower == 'waiting' || lower == 'unpaid' || lower == 'sample collected') {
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
