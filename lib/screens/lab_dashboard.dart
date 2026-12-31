import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:file_picker/file_picker.dart';
import '../config/api_config.dart';
import '../core/routes/route_constants.dart';
import '../utils/app_theme.dart';
import '../providers/auth_provider.dart';
import '../widgets/nurse_widgets.dart' show LiveClock;
import '../controllers/lab_controller.dart';
import '../services/api_service.dart';
import '../services/media_service.dart';
import '../utils/logout_helper.dart';
import '../utils/sidebar_state.dart';
import '../widgets/user_profile_dialog.dart';
import 'billing_management_view.dart';
import '../widgets/access_denied_widget.dart';
import '../utils/app_localizations.dart';
import '../widgets/app_top_bar_actions.dart';
import '../widgets/document_view_dialog.dart';
import '../widgets/notifications_dialog.dart';
import '../utils/discard_dialog_helper.dart';
import 'my_attendance_view.dart' show ProfilePunchActionsBar;
import '../utils/receipt_printer.dart';
import '../widgets/sample_barcode_widget.dart';
import '../widgets/lab_resources_management_widget.dart';
import '../widgets/custom_dropdown_search.dart';

class LabDashboardScreen extends StatefulWidget {
  final int initialIndex;
  final String departmentMode;
  const LabDashboardScreen({
    Key? key,
    this.initialIndex = 0,
    this.departmentMode = 'Laboratory',
  }) : super(key: key);

  @override
  State<LabDashboardScreen> createState() => _LabDashboardScreenState();
}

class _LabDashboardScreenState extends State<LabDashboardScreen> {
  int _selectedIndex = 0;
  final LabController _labController = LabController();

  // Dashboard & Requests state
  List<Map<String, dynamic>> _labRequests = [];
  Map<String, dynamic> _stats = {
    'pending_count': 0,
    'collected_count': 0,
    'completed_today_count': 0,
  };
  bool _isLoadingRequests = false;
  bool _isLoadingStats = false;
  String? _requestsError;

  List<Map<String, dynamic>> _technicians = [];
  List<Map<String, dynamic>> _machines = [];
  bool _isLoadingResources = false;

  // Search & Filters
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _sampleSearchController = TextEditingController();
  final TextEditingController _barcodeLookupController =
      TextEditingController();
  Timer? _barcodeScanDebounce;
  String _searchQuery = '';
  String _statusFilter = 'All'; // 'All', 'Pending', 'Sample Collected'
  String _sampleSearchQuery = '';
  String _sampleStageFilter = 'All';
  String _sampleSourceFilter = 'All';
  int? _selectedSampleId;
  Map<String, dynamic>? _inspectedSample;
  bool _isMutatingSample = false;
  bool _isLookingUpBarcode = false;
  String? _lastScanError;
  Map<String, dynamic>? _lastScannedPatient;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final List<int> _tabHistory = [];
  bool _isRestoringHistory = false;
  bool _isNavigatingBack = false;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    _fetchData();
  }

  @override
  void didUpdateWidget(covariant LabDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialIndex != oldWidget.initialIndex) {
      setState(() {
        if (!_isRestoringHistory) {
          if (_tabHistory.isEmpty ||
              _tabHistory.last != oldWidget.initialIndex) {
            _tabHistory.add(oldWidget.initialIndex);
            if (_tabHistory.length > 15) _tabHistory.removeAt(0);
          }
        }
        _isRestoringHistory = false;
        _selectedIndex = widget.initialIndex;
        if (oldWidget.initialIndex == 2 || widget.initialIndex == 2) {
          _searchController.clear();
          _searchQuery = '';
        }
      });
      if ([0, 1, 2, 6].contains(widget.initialIndex)) {
        _fetchRequests();
      }
    }
  }

  @override
  void dispose() {
    _barcodeScanDebounce?.cancel();
    _searchController.dispose();
    _sampleSearchController.dispose();
    _barcodeLookupController.dispose();
    super.dispose();
  }

  Future<void> _fetchData() async {
    await Future.wait([_fetchRequests(), _fetchStats(), _fetchResources()]);
  }

  Future<void> _fetchResources() async {
    if (mounted) {
      setState(() => _isLoadingResources = true);
    }
    try {
      final techs = await _labController.fetchTechnicians();
      final machs = await _labController.fetchMachines();
      if (mounted) {
        setState(() {
          _technicians = techs;
          _machines = machs;
          _isLoadingResources = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching resources: $e');
      if (mounted) {
        setState(() => _isLoadingResources = false);
      }
    }
  }

  Future<void> _fetchRequests() async {
    if (mounted) {
      setState(() {
        _isLoadingRequests = true;
        _requestsError = null;
      });
    }
    try {
      final reqs = await _labController.fetchLabRequests(
        department: widget.departmentMode,
      );
      if (mounted) {
        setState(() {
          _labRequests = reqs;
          _isLoadingRequests = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _requestsError = e.toString();
          _isLoadingRequests = false;
        });
      }
    }
  }

  Future<void> _fetchStats() async {
    if (mounted) {
      setState(() => _isLoadingStats = true);
    }
    try {
      final stats = await _labController.fetchLabStats();
      if (mounted) {
        setState(() {
          _stats = stats;
          _isLoadingStats = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching lab stats: $e');
      if (mounted) {
        setState(() => _isLoadingStats = false);
      }
    }
  }

  bool _isLabPaymentCleared(Map<String, dynamic> req) {
    if (req['admission_id'] != null && req['invoice_id'] == null) {
      return true;
    }
    return (req['payment_status'] ?? '').toString().trim().toLowerCase() ==
        'paid';
  }

  Future<void> _updateStatus(int id, String status) async {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    try {
      await _labController.updateLabRequest(
        id: id,
        status: status,
        processedBy: user?.id,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Test marked as $status successfully'),
          backgroundColor: Colors.green,
        ),
      );
      _fetchData();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating status: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _verifyReport(Map<String, dynamic> req) async {
    final reqId = req['id'] is int
        ? req['id'] as int
        : int.tryParse(req['id']?.toString() ?? '');
    if (reqId == null) return;
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    try {
      await _labController.verifyLabRequest(
        id: reqId,
        verifiedBy: user?.id,
        verifiedByName: user?.fullname,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Report for "${req['test_name'] ?? 'Lab Test'}" verified & published',
          ),
          backgroundColor: Colors.green,
        ),
      );
      _fetchData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Verification failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _changePage(int index) {
    if (!mounted) return;
    switch (index) {
      case 0:
        context.go(AppRoutes.labDashboard);
        break;
      case 1:
        context.go(AppRoutes.labPending);
        break;
      case 2:
        context.go(AppRoutes.labCompleted);
        break;
      case 3:
        context.go(AppRoutes.labProfile);
        break;
      case 4:
        context.go(AppRoutes.labResources);
        break;
      case 5:
        context.go(AppRoutes.labBilling);
        break;
      case 6:
        context.go(AppRoutes.labSampleTracking);
        break;
      default:
        context.go(AppRoutes.labDashboard);
    }
  }

  void _handleLabBack() {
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

    return PopScope(
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        _handleLabBack();
      },
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: AppTheme.getBackgroundColor(context),
        drawer: isMobile
            ? Drawer(child: _buildSidebar(context, isMobile: true))
            : null,
        body: SafeArea(
          bottom: false,
          child: Padding(
            padding: EdgeInsets.only(top: isMobile ? 8 : 0),
            child: Row(
              children: [
                if (!isMobile) _buildSidebar(context, isMobile: false),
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
          ),
        ),
      ),
    );
  }

  Widget _buildSidebar(BuildContext context, {bool isMobile = false}) {
    final isDark = AppTheme.isDark(context);

    return ValueListenableBuilder<bool>(
      valueListenable: SidebarState.isCollapsed,
      builder: (context, isSidebarCollapsed, _) {
        final effectiveCollapsed = isMobile ? false : isSidebarCollapsed;
        final width = isMobile
            ? double.infinity
            : (effectiveCollapsed ? 76.0 : 275.0);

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
                                      onTap: () =>
                                          SidebarState.setCollapsed(false),
                                      borderRadius: BorderRadius.circular(10),
                                      child: Padding(
                                        padding: const EdgeInsets.all(4.0),
                                        child: Image.asset(
                                          'assets/image/sriPonniLogo.png',
                                          width: 34,
                                          height: 34,
                                          errorBuilder: (_, __, ___) =>
                                              const Icon(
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
                              if (user?.hasPermission('lab_test_processing') ??
                                  false) ...[
                                _buildSidebarItem(
                                  1,
                                  Icons.biotech_outlined,
                                  context.tr(
                                    'pending_tests',
                                    fallback: 'Pending Tests',
                                  ),
                                  isMobile: isMobile,
                                  isCollapsed: showCollapsed,
                                ),
                                _buildSidebarItem(
                                  6,
                                  Icons.qr_code_scanner_rounded,
                                  context.tr(
                                    'sample_tracking',
                                    fallback: 'Sample Tracking',
                                  ),
                                  isMobile: isMobile,
                                  isCollapsed: showCollapsed,
                                ),
                                _buildSidebarItem(
                                  2,
                                  Icons.fact_check_outlined,
                                  context.tr(
                                    'completed_tests',
                                    fallback: 'Completed Tests',
                                  ),
                                  isMobile: isMobile,
                                  isCollapsed: showCollapsed,
                                ),
                                _buildSidebarItem(
                                  4,
                                  Icons.settings_suggest_outlined,
                                  context.tr(
                                    'resources',
                                    fallback: 'Resources',
                                  ),
                                  isMobile: isMobile,
                                  isCollapsed: showCollapsed,
                                ),
                              ],
                              if (user?.hasPermission('lab_billing') ?? false)
                                _buildSidebarItem(
                                  5,
                                  Icons.receipt_long_outlined,
                                  context.tr(
                                    'billing',
                                    fallback: 'Lab Billing',
                                  ),
                                  isMobile: isMobile,
                                  isCollapsed: showCollapsed,
                                ),
                              _buildSidebarItem(
                                3,
                                Icons.person_outline,
                                context.tr('profile', fallback: 'My Profile'),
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
                                  color: AppTheme.getBorderColor(
                                    context,
                                  ).withOpacity(0.6),
                                ),
                              ),
                            ),
                            child: Center(
                              child: IconButton(
                                onPressed: () =>
                                    SidebarState.setCollapsed(false),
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

                        // Footer Profile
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
                              : showCollapsed
                              ? Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Tooltip(
                                      message:
                                          '${user.fullname} (${context.translateRole(user.role)})',
                                      preferBelow: false,
                                      child: InkWell(
                                        onTap: () => UserProfileDialog.show(
                                          context,
                                          user,
                                        ),
                                        borderRadius: BorderRadius.circular(18),
                                        child: CircleAvatar(
                                          backgroundColor:
                                              AppTheme.primaryColor,
                                          radius: 18,
                                          child: Text(
                                            user.fullname.isNotEmpty
                                                ? user.fullname[0].toUpperCase()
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
                                          color: AppTheme.getTextSecondaryColor(
                                            context,
                                          ),
                                        ),
                                        visualDensity: VisualDensity.compact,
                                        constraints: const BoxConstraints(
                                          minWidth: 32,
                                          minHeight: 32,
                                        ),
                                        padding: EdgeInsets.zero,
                                        onPressed: () =>
                                            LogoutHelper.showLogoutConfirmation(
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
                                                user.fullname.isNotEmpty
                                                    ? user.fullname[0]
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
                                      onPressed: () =>
                                          LogoutHelper.showLogoutConfirmation(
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
          BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 2)),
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
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : AppTheme.getTextPrimaryColor(context),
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
      decoration: const BoxDecoration(color: Colors.transparent),
      padding: EdgeInsets.only(
        left: isMobile ? 16 : 24,
        right: isMobile ? 16 : 24,
        top: 20,
        bottom: 0,
      ),
      child: _buildBannerTopBar(isMobile),
    );
  }

  Widget _buildBannerTopBar(bool isMobile) {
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
          child: Container(
            height: 40,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: AppTheme.getCardColor(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppTheme.getBorderColor(context),
                width: 1.2,
              ),
            ),
            child: const Text(
              'SPMC Laboratory Portal',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
          ),
        ),

        const SizedBox(width: 12),
        const NotificationBellButton(
          subtitle: 'Lab orders, sample updates & urgent alerts',
        ),
        const SizedBox(width: 8),
        AppTopBarActions(
          showClock: !isMobile,
          liveClockWidget: const LiveClock(isDark: false),
        ),
      ],
    );
  }

  Widget _buildMainContent(bool isMobile) {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    switch (_selectedIndex) {
      case 0:
        return _buildDashboardView(isMobile);
      case 1:
        if (user?.hasPermission('lab_test_processing') ?? false) {
          return _buildRequestsView(isMobile, showPendingOnly: true);
        }
        return const AccessDeniedWidget();
      case 2:
        if (user?.hasPermission('lab_test_processing') ?? false) {
          return _buildRequestsView(isMobile, showPendingOnly: false);
        }
        return const AccessDeniedWidget();
      case 3:
        return _buildProfileView(isMobile);
      case 4:
        if (user?.hasPermission('lab_test_processing') ?? false) {
          return _buildResourcesView(isMobile);
        }
        return const AccessDeniedWidget();
      case 5:
        if (user?.hasPermission('lab_billing') ?? false) {
          return const BillingManagementView();
        }
        return const AccessDeniedWidget();
      case 6:
        if (user?.hasPermission('lab_test_processing') ?? false) {
          return _buildSampleTrackingView(isMobile);
        }
        return const AccessDeniedWidget();
      default:
        return _buildDashboardView(isMobile);
    }
  }

  Widget _buildDashboardView(bool isMobile) {
    final pendingCount = _stats['pending_count'] ?? 0;
    final remainingMins = _stats['remaining_working_minutes'] ?? 0;
    final completedToday = _stats['completed_today_count'] ?? 0;
    final movedTomorrow = _stats['moved_tomorrow_count'] ?? 0;
    final waitingTechnician = _stats['waiting_technician_count'] ?? 0;
    final waitingMachine = _stats['waiting_machine_count'] ?? 0;

    final remainingTimeText = remainingMins > 0
        ? _formatDuration(remainingMins as int)
        : 'Closed';
    final recentRequests = _labRequests.take(6).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Fixed Top Bar
        Container(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 10),
          color: Colors.transparent,
          child: _buildBannerTopBar(isMobile),
        ),
        // Scrollable Content
        Expanded(
          child: RefreshIndicator(
            onRefresh: _fetchData,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.all(isMobile ? 16.0 : 24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Welcome Back, Lab Team',
                    style: Theme.of(context).textTheme.displayLarge,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Process patient test requests and register observed details efficiently.',
                    style: TextStyle(
                      color: AppTheme.textSecondaryColor,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Stats Cards Responsive Grid
                  if (isMobile)
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 1.45,
                      children: [
                        _buildStatCard(
                          title: 'Pending Tests',
                          value: '$pendingCount',
                          icon: Icons.hourglass_empty_outlined,
                          color: Colors.orange,
                          bgColor: Colors.orange.shade50,
                          isMobile: true,
                        ),
                        _buildStatCard(
                          title: 'Remaining Work Time',
                          value: remainingTimeText,
                          icon: Icons.timer_outlined,
                          color: Colors.blue,
                          bgColor: Colors.blue.shade50,
                          isMobile: true,
                        ),
                        _buildStatCard(
                          title: 'Complete Today',
                          value: '$completedToday',
                          icon: Icons.check_circle_outline,
                          color: Colors.green,
                          bgColor: Colors.green.shade50,
                          isMobile: true,
                        ),
                        InkWell(
                          onTap: _showMovedToTomorrowDialog,
                          borderRadius: BorderRadius.circular(12),
                          child: _buildStatCard(
                            title: 'Moved to Tomorrow',
                            value: '$movedTomorrow',
                            icon: Icons.next_plan_outlined,
                            color: Colors.red,
                            bgColor: Colors.red.shade50,
                            isMobile: true,
                          ),
                        ),
                        InkWell(
                          onTap: () => _showWaitingResourcesDialog('technician'),
                          borderRadius: BorderRadius.circular(12),
                          child: _buildStatCard(
                            title: 'Waiting for Tech',
                            value: '$waitingTechnician',
                            icon: Icons.person_off_outlined,
                            color: Colors.purple,
                            bgColor: Colors.purple.shade50,
                            isMobile: true,
                          ),
                        ),
                        InkWell(
                          onTap: () => _showWaitingResourcesDialog('machine'),
                          borderRadius: BorderRadius.circular(12),
                          child: _buildStatCard(
                            title: 'Waiting for Machine',
                            value: '$waitingMachine',
                            icon: Icons.settings_suggest_outlined,
                            color: Colors.teal,
                            bgColor: Colors.teal.shade50,
                            isMobile: true,
                          ),
                        ),
                      ],
                    )
                  else ...[
                    // Desktop Stats Cards Row 1
                    Row(
                      children: [
                        Expanded(
                          child: _buildStatCard(
                            title: 'Pending Tests',
                            value: '$pendingCount',
                            icon: Icons.hourglass_empty_outlined,
                            color: Colors.orange,
                            bgColor: Colors.orange.shade50,
                            isMobile: false,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildStatCard(
                            title: 'Remaining Work Time',
                            value: remainingTimeText,
                            icon: Icons.timer_outlined,
                            color: Colors.blue,
                            bgColor: Colors.blue.shade50,
                            isMobile: false,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildStatCard(
                            title: 'Complete Today',
                            value: '$completedToday',
                            icon: Icons.check_circle_outline,
                            color: Colors.green,
                            bgColor: Colors.green.shade50,
                            isMobile: false,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Desktop Stats Cards Row 2
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: _showMovedToTomorrowDialog,
                            borderRadius: BorderRadius.circular(12),
                            child: _buildStatCard(
                              title: 'Moved to Tomorrow',
                              value: '$movedTomorrow',
                              icon: Icons.next_plan_outlined,
                              color: Colors.red,
                              bgColor: Colors.red.shade50,
                              isMobile: false,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: InkWell(
                            onTap: () =>
                                _showWaitingResourcesDialog('technician'),
                            borderRadius: BorderRadius.circular(12),
                            child: _buildStatCard(
                              title: 'Waiting for Technician',
                              value: '$waitingTechnician',
                              icon: Icons.person_off_outlined,
                              color: Colors.purple,
                              bgColor: Colors.purple.shade50,
                              isMobile: false,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: InkWell(
                            onTap: () => _showWaitingResourcesDialog('machine'),
                            borderRadius: BorderRadius.circular(12),
                            child: _buildStatCard(
                              title: 'Waiting for Machine',
                              value: '$waitingMachine',
                              icon: Icons.settings_suggest_outlined,
                              color: Colors.teal,
                              bgColor: Colors.teal.shade50,
                              isMobile: false,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 32),

                  // Recent Orders List Table
                  Container(
                    padding: EdgeInsets.all(isMobile ? 14 : 20),
                    decoration: BoxDecoration(
                      color: AppTheme.getCardColor(context),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppTheme.getBorderColor(
                          context,
                        ).withOpacity(0.6),
                      ),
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
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: AppTheme.primaryColor.withOpacity(
                                        0.1,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(
                                      Icons.biotech_outlined,
                                      color: AppTheme.primaryColor,
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  const Flexible(
                                    child: Text(
                                      'Recent Lab Test Orders',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: AppTheme.primaryColor,
                                      ),
                                    ),
                                  ),
                                  if (recentRequests.isNotEmpty) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.primaryColor
                                            .withOpacity(0.08),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        '${recentRequests.length}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.primaryColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: () => _changePage(1),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'View All Tests',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  SizedBox(width: 4),
                                  Icon(Icons.arrow_forward_rounded, size: 16),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (_isLoadingRequests)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(24.0),
                              child: CircularProgressIndicator(),
                            ),
                          )
                        else if (_requestsError != null)
                          Center(
                            child: Text(
                              'Error loading requests: $_requestsError',
                              style: const TextStyle(color: Colors.red),
                            ),
                          )
                        else if (recentRequests.isEmpty)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(24.0),
                              child: Text('No orders found'),
                            ),
                          )
                        else ...[
                          if (!isMobile) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryColor.withOpacity(0.04),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: AppTheme.getBorderColor(
                                    context,
                                  ).withOpacity(0.6),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      'TEST & ORDER DETAILS',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.4,
                                        color: AppTheme.getTextSecondaryColor(
                                          context,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      'PATIENT',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.4,
                                        color: AppTheme.getTextSecondaryColor(
                                          context,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      'TIMELINE',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.4,
                                        color: AppTheme.getTextSecondaryColor(
                                          context,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 136,
                                    child: Text(
                                      'STATUS',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.4,
                                        color: AppTheme.getTextSecondaryColor(
                                          context,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 122,
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        'ACTION',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.4,
                                          color: AppTheme.getTextSecondaryColor(
                                            context,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 4),
                          ] else
                            const Divider(height: 1),
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: recentRequests.length,
                            separatorBuilder: (_, __) => Divider(
                              height: 1,
                              color: AppTheme.getBorderColor(
                                context,
                              ).withOpacity(0.55),
                            ),
                            itemBuilder: (context, idx) {
                              final req = recentRequests[idx];
                              final formattedDate = _formatDate(
                                req['created_at'],
                              );
                              final rawTat = req['target_tat_minutes'];
                              final tatMinutes = rawTat is int
                                  ? rawTat
                                  : int.tryParse(rawTat?.toString() ?? '') ?? 0;
                              final durationLabel = rawTat != null
                                  ? _formatDuration(tatMinutes)
                                  : 'Not Set';

                              Widget buildActionBtn({bool compact = false}) {
                                final status = req['status'];
                                final isPaid = _isLabPaymentCleared(req);
                                if (!isPaid &&
                                    (status == 'Pending' ||
                                        status == 'Sample Collected')) {
                                  return OutlinedButton(
                                    onPressed: () {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Payment required: Please complete the Lab bill payment before performing this test.',
                                          ),
                                          backgroundColor: Colors.orange,
                                        ),
                                      );
                                    },
                                    style: OutlinedButton.styleFrom(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: compact ? 10 : 12,
                                        vertical: 0,
                                      ),
                                      minimumSize: Size(
                                        compact ? 0 : 88,
                                        compact ? 32 : 34,
                                      ),
                                      maximumSize: Size(150, compact ? 32 : 34),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      side: const BorderSide(
                                        color: Color(0xFFF59E0B),
                                      ),
                                      foregroundColor: const Color(0xFFB45309),
                                    ),
                                    child: const Text(
                                      'Fees Payment Pending',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  );
                                }
                                final isVerifiedAccepted =
                                    _isSampleVerifiedAndAccepted(req);
                                final isVerifiedOnly = _isSampleVerifiedOnly(
                                  req,
                                );
                                final isDispatched =
                                    _isSampleDispatchedForVerification(req);
                                final label = status == 'Pending Verification'
                                    ? 'Verify Report'
                                    : status == 'Completed'
                                    ? 'View'
                                    : isVerifiedAccepted
                                    ? 'Enter Results'
                                    : isVerifiedOnly
                                    ? 'Accept Sample'
                                    : isDispatched
                                    ? 'Verify Sample'
                                    : 'Awaiting Dispatch';
                                return OutlinedButton(
                                  onPressed: () {
                                    if (status == 'Pending Verification') {
                                      _verifyReport(req);
                                    } else if (status == 'Completed') {
                                      _selectedIndex = 2; // Move to Completed
                                      setState(() {});
                                    } else if (isVerifiedAccepted) {
                                      _showResultsEntryDialog(req);
                                    } else if (isVerifiedOnly) {
                                      _quickAdvanceSampleStage(
                                        req,
                                        'Sample Accepted',
                                      );
                                    } else if (isDispatched) {
                                      _quickAdvanceSampleStage(
                                        req,
                                        'Sample Verified',
                                      );
                                    } else {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Sample must be collected and dispatched by Nurse before Verification & Accept.',
                                          ),
                                          backgroundColor: Colors.orange,
                                        ),
                                      );
                                    }
                                  },
                                  style: OutlinedButton.styleFrom(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: compact ? 12 : 14,
                                      vertical: 0,
                                    ),
                                    minimumSize: Size(
                                      compact ? 0 : 88,
                                      compact ? 32 : 34,
                                    ),
                                    maximumSize: Size(140, compact ? 32 : 34),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    side: BorderSide(
                                      color: AppTheme.primaryColor.withOpacity(
                                        0.55,
                                      ),
                                    ),
                                    foregroundColor: AppTheme.primaryColor,
                                    backgroundColor:
                                        status == 'Sample Collected'
                                        ? AppTheme.primaryColor.withOpacity(
                                            0.05,
                                          )
                                        : Colors.transparent,
                                  ),
                                  child: Text(
                                    label,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                );
                              }

                              if (isMobile) {
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12.0,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              req['test_name'] ?? 'Lab Test',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color:
                                                    AppTheme.getTextPrimaryColor(
                                                      context,
                                                    ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          _buildStatusBadge(req['status']),
                                        ],
                                      ),
                                      const SizedBox(height: 5),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.person_outline,
                                            size: 14,
                                            color:
                                                AppTheme.getTextSecondaryColor(
                                                  context,
                                                ),
                                          ),
                                          const SizedBox(width: 4),
                                          Expanded(
                                            child: Text(
                                              '${req['patient_name'] ?? 'Unknown'} (${req['patient_display_id'] ?? ''})',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 12,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          Text(
                                            'Dr. ${req['doctor_name'] ?? ''}',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color:
                                                  AppTheme.getTextSecondaryColor(
                                                    context,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          InkWell(
                                            onTap: () =>
                                                _showEditDurationDialog(req),
                                            borderRadius: BorderRadius.circular(
                                              5,
                                            ),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: AppTheme.logoRed
                                                    .withOpacity(0.08),
                                                borderRadius:
                                                    BorderRadius.circular(5),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    'Est: $durationLabel',
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      color: AppTheme.logoRed,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 4),
                                                  const Icon(
                                                    Icons.edit_outlined,
                                                    size: 11,
                                                    color: AppTheme.logoRed,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          _buildReportSeverityBadge(_calculateOverallReportSeverity(req)),
                  _buildPriorityBadge(req['priority']),
                                          _buildOrderSourceBadge(req),
                                          if (req['queue_position'] != null &&
                                              req['status'] != 'Completed')
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: AppTheme.primaryColor
                                                    .withOpacity(0.06),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                'Pos #${req['queue_position']}',
                                                style: const TextStyle(
                                                  fontSize: 10,
                                                  color: AppTheme.primaryColor,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'Ordered: $formattedDate',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color:
                                                  AppTheme.getTextSecondaryColor(
                                                    context,
                                                  ),
                                            ),
                                          ),
                                          buildActionBtn(compact: true),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              }

                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 14,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            req['test_name'] ?? 'Lab Test',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14.5,
                                              color:
                                                  AppTheme.getTextPrimaryColor(
                                                    context,
                                                  ),
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            'Ordered by Dr. ${req['doctor_name'] ?? '—'}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color:
                                                  AppTheme.getTextSecondaryColor(
                                                    context,
                                                  ),
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 5,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              _buildPriorityBadge(
                                                req['priority'],
                                              ),
                                              _buildOrderSourceBadge(req),
                                              if (req['queue_position'] !=
                                                      null &&
                                                  req['status'] != 'Completed')
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: AppTheme.primaryColor
                                                        .withOpacity(0.06),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          4,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    'Pos #${req['queue_position']}',
                                                    style: const TextStyle(
                                                      fontSize: 10.5,
                                                      color:
                                                          AppTheme.primaryColor,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                              InkWell(
                                                onTap: () =>
                                                    _showEditDurationDialog(
                                                      req,
                                                    ),
                                                borderRadius:
                                                    BorderRadius.circular(5),
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 7,
                                                        vertical: 2.5,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: AppTheme.logoRed
                                                        .withOpacity(0.07),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          5,
                                                        ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      const Icon(
                                                        Icons.timer_outlined,
                                                        size: 11.5,
                                                        color: AppTheme.logoRed,
                                                      ),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        'Est: $durationLabel',
                                                        style: const TextStyle(
                                                          fontSize: 11,
                                                          color:
                                                              AppTheme.logoRed,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 4),
                                                      const Icon(
                                                        Icons.edit_outlined,
                                                        size: 11,
                                                        color: AppTheme.logoRed,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              if (req['scheduled_start_override'] !=
                                                      null &&
                                                  req['status'] != 'Completed')
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.blue.shade50,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          4,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    'Rescheduled: ${DateFormat('dd-MMM-yyyy').format(DateTime.parse(req['scheduled_start_override']).toLocal())}',
                                                    style: TextStyle(
                                                      fontSize: 10.5,
                                                      color:
                                                          Colors.blue.shade700,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      flex: 2,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            req['patient_name'] ?? 'Unknown',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13.5,
                                              color:
                                                  AppTheme.getTextPrimaryColor(
                                                    context,
                                                  ),
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            req['patient_display_id'] ?? '',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w500,
                                              color:
                                                  AppTheme.getTextSecondaryColor(
                                                    context,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      flex: 2,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Ordered',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              color:
                                                  AppTheme.getTextSecondaryColor(
                                                    context,
                                                  ),
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 1),
                                          Text(
                                            formattedDate,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color:
                                                  AppTheme.getTextPrimaryColor(
                                                    context,
                                                  ),
                                            ),
                                          ),
                                          if (req['status'] != 'Completed' &&
                                              req['estimated_completion_at'] !=
                                                  null) ...[
                                            const SizedBox(height: 6),
                                            const Text(
                                              'Est. Completion',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                color: AppTheme.secondaryColor,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(height: 1),
                                            Text(
                                              _formatDate(
                                                req['estimated_completion_at'],
                                              ),
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppTheme.secondaryColor,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    SizedBox(
                                      width: 136,
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: _buildStatusBadge(req['status']),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    SizedBox(
                                      width: 122,
                                      child: Align(
                                        alignment: Alignment.centerRight,
                                        child: buildActionBtn(),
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
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required Color bgColor,
    bool isMobile = false,
  }) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor.withOpacity(0.4)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: bgColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, color: color, size: 20),
                    ),
                    Flexible(
                      child: Text(
                        value,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          height: 1.1,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.textSecondaryColor,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            )
          : Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        value,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondaryColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildOrderSourceBadge(Map<String, dynamic> req) {
    final bool isIpd =
        req['order_source'] == 'IPD' || req['admission_id'] != null;
    final ward = req['ward_type']?.toString();
    final bed = req['bed_number']?.toString();
    final String label = isIpd
        ? (ward != null && ward.isNotEmpty
              ? (bed != null && bed.isNotEmpty
                    ? 'IPD • $ward ($bed)'
                    : 'IPD • $ward')
              : 'IPD')
        : 'OPD';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: isIpd ? Colors.purple.shade50 : Colors.teal.shade50,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: isIpd ? Colors.purple.shade200 : Colors.teal.shade200,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: isIpd ? Colors.purple.shade800 : Colors.teal.shade800,
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String? status) {
    Color bg;
    Color text;
    switch (status) {
      case 'Completed':
        bg = Colors.green.shade50;
        text = Colors.green;
        break;
      case 'Pending Verification':
        bg = Colors.deepPurple.shade50;
        text = Colors.deepPurple;
        break;
      case 'Sample Collected':
        bg = Colors.blue.shade50;
        text = Colors.blue;
        break;
      default:
        bg = Colors.orange.shade50;
        text = Colors.orange;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status ?? 'Pending',
        style: TextStyle(
          color: text,
          fontWeight: FontWeight.bold,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _buildRequestsView(bool isMobile, {required bool showPendingOnly}) {
    // Apply search filter and status tabs
    final filtered = _labRequests.where((req) {
      final matchesSearch =
          (req['patient_name'] ?? '').toString().toLowerCase().contains(
            _searchQuery,
          ) ||
          (req['patient_display_id'] ?? '').toString().toLowerCase().contains(
            _searchQuery,
          ) ||
          (req['sample_barcode'] ?? '').toString().toLowerCase().contains(
            _searchQuery,
          ) ||
          (req['test_name'] ?? '').toString().toLowerCase().contains(
            _searchQuery,
          );

      final reqStatus = req['status'] ?? 'Sample Collection Pending';
      final effectiveStage = _effectiveSampleStage(req);
      if (showPendingOnly) {
        if (reqStatus == 'Completed' || effectiveStage == 'Completed')
          return false;
        // Once sample is received in Lab (dispatched by Nurse), move to Sample Tracking and remove from Pending Tests
        if (_isSampleDispatchedOrBeyond(req) &&
            reqStatus != 'Pending Verification') {
          return false;
        }
        if (_statusFilter != 'All') {
          if (_statusFilter == 'Sample Collection Pending') {
            if (effectiveStage != 'Sample Collection Pending' &&
                reqStatus != 'Pending' &&
                reqStatus != 'Sample Collection Pending') {
              return false;
            }
          } else if (effectiveStage != _statusFilter &&
              reqStatus != _statusFilter) {
            return false;
          }
        }
      } else {
        if (reqStatus != 'Completed' && effectiveStage != 'Completed')
          return false;
      }

      return matchesSearch;
    }).toList();

    return RefreshIndicator(
      onRefresh: _fetchRequests,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title Header
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  showPendingOnly ? 'Pending Tests' : 'Completed Tests',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  showPendingOnly
                      ? 'Process and manage patient pending laboratory tests'
                      : 'History of completed laboratory tests and records',
                  style: const TextStyle(
                    color: AppTheme.textSecondaryColor,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          // Filter Panel
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: isMobile ? 16 : 24,
              vertical: 12,
            ),
            child: isMobile
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.borderColor),
                        ),
                        child: TextField(
                          controller: _searchController,
                          onChanged: (v) =>
                              setState(() => _searchQuery = v.toLowerCase()),
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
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
                            suffixIcon: _searchQuery.isNotEmpty
                                ? MouseRegion(
                                    cursor: SystemMouseCursors.click,
                                    child: GestureDetector(
                                      onTap: () {
                                        _searchController.clear();
                                        setState(() => _searchQuery = '');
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
                            filled: false,
                          ),
                        ),
                      ),
                      if (showPendingOnly) ...[
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildFilterTab('All'),
                              const SizedBox(width: 8),
                              _buildFilterTab('Fees Payment Pending'),
                              const SizedBox(width: 8),
                              _buildFilterTab('Sample Collection Pending'),
                              const SizedBox(width: 8),
                              _buildFilterTab('Sample Collected'),
                            ],
                          ),
                        ),
                      ],
                    ],
                  )
                : Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.borderColor),
                          ),
                          child: TextField(
                            controller: _searchController,
                            onChanged: (v) =>
                                setState(() => _searchQuery = v.toLowerCase()),
                            decoration: InputDecoration(
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              hintText:
                                  'Search by Patient Name, ID, or Test...',
                              hintStyle: const TextStyle(
                                fontSize: 13,
                                color: AppTheme.textSecondaryColor,
                              ),
                              prefixIcon: const Icon(
                                Icons.search,
                                size: 16,
                                color: AppTheme.textSecondaryColor,
                              ),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? MouseRegion(
                                      cursor: SystemMouseCursors.click,
                                      child: GestureDetector(
                                        onTap: () {
                                          _searchController.clear();
                                          setState(() => _searchQuery = '');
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
                              filled: false,
                            ),
                          ),
                        ),
                      ),
                      if (showPendingOnly) ...[
                        const SizedBox(width: 16),
                        _buildFilterTab('All'),
                        const SizedBox(width: 8),
                        _buildFilterTab('Fees Payment Pending'),
                        const SizedBox(width: 8),
                        _buildFilterTab('Sample Collection Pending'),
                        const SizedBox(width: 8),
                        _buildFilterTab('Sample Collected'),
                      ],
                    ],
                  ),
          ),

          // Requests List
          Expanded(
            child: _isLoadingRequests
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                ? Center(
                    child: Text(
                      _searchQuery.isEmpty
                          ? 'No requests found'
                          : 'No matching results found',
                      style: const TextStyle(
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.all(isMobile ? 16 : 24),
                    itemCount: filtered.length,
                    itemBuilder: (context, idx) {
                      final req = filtered[idx];
                      return showPendingOnly
                          ? _buildPendingRequestCard(req, isMobile)
                          : _buildCompletedRequestCard(req, isMobile);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterTab(String label) {
    final isActive = _statusFilter == label;
    return InkWell(
      onTap: () => setState(() => _statusFilter = label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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

  Widget _buildPendingRequestCard(Map<String, dynamic> req, bool isMobile) {
    final orderedDate = _formatDate(req['created_at']);
    final isSampleCollected = req['status'] == 'Sample Collected';
    final isPendingVerification = req['status'] == 'Pending Verification';
    final rawTat = req['target_tat_minutes'];
    final tatMinutes = rawTat is int
        ? rawTat
        : int.tryParse(rawTat?.toString() ?? '') ?? 0;
    final durationLabel = rawTat != null
        ? _formatDuration(tatMinutes)
        : 'Not Set';
    final currentPriority = (req['priority'] ?? 'Normal').toString();

    Widget buildInfoTile(
      IconData icon,
      String label,
      String value, {
      Color? valueColor,
    }) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 13.5,
            color: valueColor ?? AppTheme.getTextSecondaryColor(context),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: RichText(
              text: TextSpan(
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.getTextSecondaryColor(context),
                ),
                children: [
                  TextSpan(
                    text: '$label: ',
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  TextSpan(
                    text: value,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color:
                          valueColor ?? AppTheme.getTextPrimaryColor(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    Widget buildDurationPill() {
      return InkWell(
        onTap: () => _showEditDurationDialog(req),
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: AppTheme.logoRed.withOpacity(0.08),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: AppTheme.logoRed.withOpacity(0.2)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.timer_outlined,
                size: 13,
                color: AppTheme.logoRed,
              ),
              const SizedBox(width: 4),
              Text(
                'Est. Duration: $durationLabel',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppTheme.logoRed,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 5),
              const Icon(
                Icons.edit_outlined,
                size: 12,
                color: AppTheme.logoRed,
              ),
            ],
          ),
        ),
      );
    }

    final patientPanel = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withOpacity(0.025),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppTheme.getBorderColor(context).withOpacity(0.55),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.person_outline,
                size: 14,
                color: AppTheme.getTextSecondaryColor(context),
              ),
              const SizedBox(width: 6),
              Text(
                'PATIENT DETAILS',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: AppTheme.getTextSecondaryColor(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            req['patient_name'] ?? 'Unknown',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppTheme.getTextPrimaryColor(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${req['patient_display_id'] ?? '--'} • ${req['patient_gender'] ?? '--'} • ${req['patient_age'] ?? '--'} years',
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.getTextSecondaryColor(context),
            ),
          ),
          if ((req['sample_barcode'] ?? '').toString().trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.09),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Barcode: ${req['sample_barcode']}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'monospace',
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ),
                Text(
                  _normalizeSampleStage(
                    (req['sample_status'] ?? '').toString(),
                  ),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _sampleStageColor(_effectiveSampleStage(req)),
                  ),
                ),
              ],
            ),
            if ((req['collected_by'] ?? '').toString().trim().isNotEmpty ||
                req['dispatched_at'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  '${(req['collected_by'] ?? '').toString().trim().isNotEmpty ? 'Collected by ${req['collected_by']}' : ''}'
                  '${req['dispatched_at'] != null ? ' • Dispatched: ${_formatDate(req['dispatched_at'])}' : ''}',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.getTextSecondaryColor(context),
                  ),
                ),
              ),
          ],
        ],
      ),
    );

    final clinicalPanel = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withOpacity(0.025),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppTheme.getBorderColor(context).withOpacity(0.55),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.medical_information_outlined,
                size: 14,
                color: AppTheme.getTextSecondaryColor(context),
              ),
              const SizedBox(width: 6),
              Text(
                'CLINICAL INDICATION',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: AppTheme.getTextSecondaryColor(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Diagnosis: ${req['diagnosis'] ?? 'N/A'}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.getTextPrimaryColor(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Symptoms: ${req['symptoms'] ?? 'N/A'}',
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.getTextSecondaryColor(context),
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );

    final prioritySelector = PopupMenuButton<String>(
      initialValue: ['Normal', 'Urgent', 'Emergency'].contains(currentPriority)
          ? currentPriority
          : 'Normal',
      tooltip: 'Change priority',
      onSelected: (newPriority) async {
        if (newPriority == currentPriority) return;
        try {
          await _labController.updateLabRequest(
            id: req['id'],
            status: req['status'],
            priority: newPriority,
          );
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Priority updated to $newPriority'),
              backgroundColor: Colors.green,
            ),
          );
          _fetchData();
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
          );
        }
      },
      itemBuilder: (ctx) => ['Normal', 'Urgent', 'Emergency']
          .map(
            (val) => PopupMenuItem<String>(
              value: val,
              child: Row(
                children: [
                  Icon(
                    Icons.circle,
                    size: 9,
                    color: val == 'Emergency'
                        ? AppTheme.logoRed
                        : val == 'Urgent'
                        ? Colors.orange.shade700
                        : Colors.green.shade700,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    val,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: val == currentPriority
                          ? FontWeight.bold
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: AppTheme.getCardColor(context),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.getBorderColor(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Priority: ',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.getTextSecondaryColor(context),
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              currentPriority,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: AppTheme.primaryColor,
            ),
          ],
        ),
      ),
    );

    final delayButton = OutlinedButton.icon(
      onPressed: () => _showDelayDialog(req),
      icon: const Icon(
        Icons.pause_circle_outline,
        size: 15,
        color: AppTheme.logoRed,
      ),
      label: const Text(
        'Delay / Log Issue',
        style: TextStyle(
          color: AppTheme.logoRed,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
        minimumSize: const Size(0, 34),
        maximumSize: const Size(200, 34),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        side: BorderSide(color: AppTheme.logoRed.withOpacity(0.35)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );

    final rescheduleButton = OutlinedButton.icon(
      onPressed: () => _showRescheduleDialog(req),
      icon: const Icon(
        Icons.calendar_today_outlined,
        size: 14,
        color: AppTheme.primaryColor,
      ),
      label: const Text(
        'Reschedule',
        style: TextStyle(
          color: AppTheme.primaryColor,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
        minimumSize: const Size(0, 34),
        maximumSize: const Size(180, 34),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        side: BorderSide(color: AppTheme.primaryColor.withOpacity(0.35)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );

    final bool isPaidForTest = _isLabPaymentCleared(req);
    final primaryActionButton = isPendingVerification
        ? Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _showResultsEntryDialog(req),
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text(
                  'Review / Edit',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.primaryColor,
                  side: BorderSide(
                    color: AppTheme.primaryColor.withOpacity(0.5),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 0,
                  ),
                  minimumSize: const Size(0, 38),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _verifyReport(req),
                icon: const Icon(
                  Icons.verified_outlined,
                  size: 17,
                  color: Colors.white,
                ),
                label: const Text(
                  'Verify & Publish',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.deepPurple,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 0,
                  ),
                  minimumSize: const Size(0, 38),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ],
          )
        : !isPaidForTest
        ? OutlinedButton.icon(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Payment required: Please complete the Lab bill payment before performing this test.',
                  ),
                  backgroundColor: Colors.orange,
                ),
              );
            },
            icon: const Icon(
              Icons.payments_outlined,
              size: 16,
              color: Color(0xFFB45309),
            ),
            label: const Text(
              'Fees Payment Pending',
              style: TextStyle(
                color: Color(0xFFB45309),
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFFF59E0B)),
              backgroundColor: const Color(0xFFFFFBEB),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
              minimumSize: const Size(0, 38),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          )
        : _isSampleVerifiedAndAccepted(req)
        ? ElevatedButton.icon(
            onPressed: () => _showResultsEntryDialog(req),
            icon: const Icon(Icons.edit_note, size: 18, color: Colors.white),
            label: const Text(
              'Enter Lab Results',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryColor,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
              minimumSize: const Size(0, 38),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          )
        : _isSampleVerifiedOnly(req)
        ? ElevatedButton.icon(
            onPressed: _isMutatingSample
                ? null
                : () => _quickAdvanceSampleStage(req, 'Sample Accepted'),
            icon: const Icon(
              Icons.check_circle_outline,
              size: 17,
              color: Colors.white,
            ),
            label: const Text(
              'Accept Sample',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF16A34A),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 0),
              minimumSize: const Size(0, 38),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          )
        : _isSampleDispatchedForVerification(req)
        ? ElevatedButton.icon(
            onPressed: _isMutatingSample
                ? null
                : () => _quickAdvanceSampleStage(req, 'Sample Verified'),
            icon: const Icon(
              Icons.verified_user_outlined,
              size: 17,
              color: Colors.white,
            ),
            label: const Text(
              'Verify Sample',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0284C7),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 0),
              minimumSize: const Size(0, 38),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          )
        : OutlinedButton.icon(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Sample must be collected and dispatched by Nurse in Sample Tracking before Verification & Accept.',
                  ),
                  backgroundColor: Colors.orange,
                ),
              );
            },
            icon: const Icon(
              Icons.hourglass_top_rounded,
              size: 16,
              color: Color(0xFF475569),
            ),
            label: const Text(
              'Awaiting Nurse Dispatch',
              style: TextStyle(
                color: Color(0xFF475569),
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFFCBD5E1)),
              backgroundColor: const Color(0xFFF8FAFC),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
              minimumSize: const Size(0, 38),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          );

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: EdgeInsets.all(isMobile ? 16 : 20),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppTheme.getBorderColor(context).withOpacity(0.6),
        ),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.science_outlined,
                  size: 20,
                  color: AppTheme.primaryColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      req['test_name'] ?? 'Lab Test',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Requested by Dr. ${req['doctor_name'] ?? '--'}',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.getTextSecondaryColor(context),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _buildReportSeverityBadge(_calculateOverallReportSeverity(req)),
                  _buildPriorityBadge(req['priority']),
                        _buildOrderSourceBadge(req),
                        _buildSampleStatusBadge(_effectiveSampleStage(req)),
                        buildDurationPill(),
                        if (req['schedule_status'] != null &&
                            req['schedule_status'] != 'Scheduled')
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  req['schedule_status'] ==
                                      'Waiting for Technician'
                                  ? Colors.purple.shade50
                                  : Colors.teal.shade50,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              req['schedule_status'],
                              style: TextStyle(
                                fontSize: 10.5,
                                color:
                                    req['schedule_status'] ==
                                        'Waiting for Technician'
                                    ? Colors.purple.shade800
                                    : Colors.teal.shade800,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        if (req['delay_reason'] != null &&
                            req['delay_reason'].toString().isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.warning_amber_rounded,
                                  size: 12,
                                  color: Colors.red,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    'Delayed: ${req['delay_reason']}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.red,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              _buildStatusBadge(req['status']),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.03),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppTheme.getBorderColor(context).withOpacity(0.45),
              ),
            ),
            child: Wrap(
              spacing: 18,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                buildInfoTile(Icons.schedule_outlined, 'Placed', orderedDate),
                if (req['queue_position'] != null)
                  buildInfoTile(
                    Icons.format_list_numbered_rounded,
                    'Queue Position',
                    '#${req['queue_position']}',
                    valueColor: AppTheme.primaryColor,
                  ),
                if (req['estimated_completion_at'] != null)
                  buildInfoTile(
                    Icons.event_available_outlined,
                    'Est. Completion',
                    _formatDate(req['estimated_completion_at']),
                    valueColor: AppTheme.secondaryColor,
                  ),
                if (req['scheduled_start_override'] != null)
                  buildInfoTile(
                    Icons.event_repeat_outlined,
                    'Rescheduled',
                    DateFormat('dd-MMM-yyyy').format(
                      DateTime.parse(req['scheduled_start_override']).toLocal(),
                    ),
                    valueColor: Colors.blue.shade700,
                  ),
                if (req['technician_name'] != null)
                  buildInfoTile(
                    Icons.badge_outlined,
                    'Staff',
                    '${req['technician_name']}',
                  ),
                if (req['machine_name'] != null)
                  buildInfoTile(
                    Icons.precision_manufacturing_outlined,
                    'Machine',
                    '${req['machine_name']}',
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (isMobile)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                patientPanel,
                const SizedBox(height: 10),
                clinicalPanel,
              ],
            )
          else
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: patientPanel),
                  const SizedBox(width: 12),
                  Expanded(child: clinicalPanel),
                ],
              ),
            ),
          const SizedBox(height: 14),
          Divider(
            height: 1,
            color: AppTheme.getBorderColor(context).withOpacity(0.55),
          ),
          const SizedBox(height: 12),
          if (isMobile) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [prioritySelector, delayButton, rescheduleButton],
            ),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: primaryActionButton),
          ] else
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [prioritySelector, delayButton, rescheduleButton],
                  ),
                ),
                const SizedBox(width: 12),
                primaryActionButton,
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildCompletedRequestCard(Map<String, dynamic> req, bool isMobile) {
    final orderedDate = _formatDate(req['created_at']);
    final processedDate = _formatDate(
      req['actual_completion_at'] ?? req['updated_at'],
    );

    // Parse results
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
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor.withValues(alpha: 0.6)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: EdgeInsets.symmetric(
              horizontal: isMobile ? 14 : 20,
              vertical: 8,
            ),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.science_outlined,
                        size: 16,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        req['test_name'] ?? 'Lab Test',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.person_outline_rounded,
                      size: 16,
                      color: AppTheme.textPrimaryColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: (req['patient_name'] ?? 'Unknown Patient')
                                  .toString(),
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimaryColor,
                              ),
                            ),
                            if ((req['patient_display_id'] ?? '')
                                .toString()
                                .trim()
                                .isNotEmpty)
                              TextSpan(
                                text: ' (${req['patient_display_id']})',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (req['target_tat_minutes'] != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Estimated Result Duration: ${_formatDuration(req['target_tat_minutes'] is int ? req['target_tat_minutes'] as int : int.tryParse(req['target_tat_minutes']?.toString() ?? '') ?? 0)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.logoRed,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ],
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6.0),
              child: Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Completed: $processedDate',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                  if (req['actual_tat_minutes'] != null)
                    Text(
                      '• Actual TAT: ${req['actual_tat_minutes']} mins',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.primaryColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  _buildReportSeverityBadge(_calculateOverallReportSeverity(req)),
                  _buildPriorityBadge(req['priority']),
                  _buildOrderSourceBadge(req),
                  if (req['completion_status'] != null)
                    _buildCompletionStatusBadge(req['completion_status']),
                ],
              ),
            ),
            childrenPadding: EdgeInsets.all(isMobile ? 14 : 20),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Divider(height: 1, color: AppTheme.borderColor),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 4,
                    height: 16,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'TEST PARAMETER MEASUREMENTS',
                      style: TextStyle(
                        fontSize: isMobile ? 12 : 13,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                  if (resultsList.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${resultsList.length} Parameters',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.primaryColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              if (resultsList.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.backgroundColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'No parameters registered for this test',
                    style: TextStyle(
                      fontStyle: FontStyle.italic,
                      fontSize: 13,
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                )
              else if (isMobile)
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.borderColor),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: resultsList.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final res = entry.value;
                      final isEven = idx % 2 == 0;
                      final paramName = res['parameter']?.toString() ?? '';
                      final valStr = res['value']?.toString() ?? '';
                      final unitStr = (res['unit']?.toString() ?? '').trim();
                      final refStr = (res['reference_range']?.toString() ?? '')
                          .trim();
                      final fullValue = unitStr.isNotEmpty
                          ? '$valStr $unitStr'
                          : valStr;

                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isEven
                              ? Colors.white
                              : const Color(0xFFFBFDFF),
                          border: idx < resultsList.length - 1
                              ? const Border(
                                  bottom: BorderSide(
                                    color: Color(0xFFF1F5F9),
                                    width: 1,
                                  ),
                                )
                              : null,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    paramName,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.textPrimaryColor,
                                    ),
                                  ),
                                ),
                                if (_resolveParameterStatus(res).isNotEmpty)
                                  _buildParameterStatusBadge(
                                    _resolveParameterStatus(res),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryColor.withOpacity(0.07),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                fullValue,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                            ),
                            if (refStr.isNotEmpty) ...[
                              const SizedBox(height: 5),
                              Text(
                                'Reference Range: $refStr',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.borderColor),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Table(
                    columnWidths: const {
                      0: FlexColumnWidth(2.1),
                      1: FlexColumnWidth(1.4),
                      2: FlexColumnWidth(0.9),
                      3: FlexColumnWidth(1.6),
                      4: FlexColumnWidth(1.1),
                    },
                    children: [
                      TableRow(
                        decoration: BoxDecoration(
                          color: AppTheme.getTableHeadingRowColor(context),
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
                          ),
                          AppTheme.tableRowHeaderCell(
                            context: context,
                            label: 'Observed Value',
                            icon: Icons.biotech_outlined,
                          ),
                          AppTheme.tableRowHeaderCell(
                            context: context,
                            label: 'Unit',
                            icon: Icons.straighten_outlined,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10.0,
                              vertical: 10.0,
                            ),
                          ),
                          AppTheme.tableRowHeaderCell(
                            context: context,
                            label: 'Reference Range',
                            icon: Icons.rule_outlined,
                          ),
                          AppTheme.tableRowHeaderCell(
                            context: context,
                            label: 'Status',
                            icon: Icons.flag_outlined,
                          ),
                        ],
                      ),
                      ...resultsList.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final res = entry.value;
                        final isEven = idx % 2 == 0;
                        return TableRow(
                          decoration: BoxDecoration(
                            color: isEven
                                ? Colors.white
                                : const Color(0xFFFBFDFF),
                            border: const Border(
                              bottom: BorderSide(
                                color: Color(0xFFF1F5F9),
                                width: 1,
                              ),
                            ),
                          ),
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12.0,
                                vertical: 10.0,
                              ),
                              child: Text(
                                res['parameter'] ?? '',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12.0,
                                vertical: 8.0,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryColor.withOpacity(
                                    0.07,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  res['value'] ?? '',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryColor,
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10.0,
                                vertical: 10.0,
                              ),
                              child: Text(
                                res['unit'] ?? '',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondaryColor,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12.0,
                                vertical: 10.0,
                              ),
                              child: Text(
                                res['reference_range'] ?? '',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10.0,
                                vertical: 8.0,
                              ),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: _buildParameterStatusBadge(
                                  _resolveParameterStatus(res),
                                ),
                              ),
                            ),
                          ],
                        );
                      }),
                    ],
                  ),
                ),
              const SizedBox(height: 20),
              if (req['remarks'] != null &&
                  req['remarks'].toString().isNotEmpty) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.notes_rounded,
                            size: 16,
                            color: AppTheme.primaryColor,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'REMARKS / OBSERVATION NOTES',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        req['remarks'],
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.textPrimaryColor,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Builder(
                builder: (ctx) {
                  final rawAttachment = (req['attachment_url'] ?? '')
                      .toString()
                      .trim();
                  final isRealUrl = _isRealAttachmentUrl(rawAttachment);
                  final effectiveUrl = isRealUrl
                      ? rawAttachment
                      : '${ApiEndpoints.baseUrl}/lab/requests/${req['id']}/pdf';
                  final isAutoPdf =
                      !isRealUrl ||
                      rawAttachment.contains('/lab_reports/lab_report_') ||
                      rawAttachment.toLowerCase().endsWith('/pdf');
                  final isImage =
                      isRealUrl && _isImageAttachment(rawAttachment);
                  final displayName = isRealUrl
                      ? _extractAttachmentFileName(
                          rawAttachment,
                          fallbackReq: req,
                        )
                      : 'Lab_Report_${req['id']}.pdf';

                  return InkWell(
                    onTap: () => showDocumentViewer(
                      context,
                      effectiveUrl,
                      '${req['test_name'] ?? 'Lab'} Report',
                      fileName: displayName,
                    ),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppTheme.primaryColor.withOpacity(0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color:
                                  (isImage
                                          ? AppTheme.primaryColor
                                          : AppTheme.logoRed)
                                      .withOpacity(0.08),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              isImage
                                  ? Icons.image_outlined
                                  : Icons.picture_as_pdf_rounded,
                              size: 18,
                              color: isImage
                                  ? AppTheme.primaryColor
                                  : AppTheme.logoRed,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isAutoPdf
                                      ? 'Auto-Generated Report PDF'
                                      : 'Uploaded Report Document',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.textSecondaryColor,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  displayName,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.textPrimaryColor,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            onPressed: () => showDocumentViewer(
                              context,
                              effectiveUrl,
                              '${req['test_name'] ?? 'Lab'} Report',
                              fileName: displayName,
                            ),
                            icon: const Icon(
                              Icons.visibility_outlined,
                              size: 15,
                            ),
                            label: Text(
                              isImage ? 'View File' : 'View PDF',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 0,
                              ),
                              minimumSize: const Size(0, 32),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              side: BorderSide(
                                color: AppTheme.primaryColor.withOpacity(0.45),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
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
        ),
      ),
    );
  }

  Widget _buildProfileView(bool isMobile) {
    final user = Provider.of<AuthProvider>(context).user;
    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 16.0 : 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'My Profile',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: AppTheme.cardDecoration,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: AppTheme.primaryColor.withOpacity(0.1),
                      radius: 40,
                      child: Text(
                        user?.fullname.isNotEmpty == true
                            ? user!.fullname[0].toUpperCase()
                            : 'L',
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.fullname ?? 'Lab Technician',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            user?.role ?? 'Lab Technician',
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppTheme.logoRed,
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
                const SizedBox(height: 32),
                const Divider(),
                const SizedBox(height: 24),
                _buildProfileRow(
                  'Staff Unique ID',
                  user?.staffUniqueId ?? '-',
                  Icons.badge_outlined,
                ),
                _buildProfileRow(
                  'Email Address',
                  user?.email ?? '-',
                  Icons.alternate_email,
                ),
                _buildProfileRow(
                  'Mobile Number',
                  user?.mobile ?? '-',
                  Icons.phone_android_outlined,
                ),
                _buildProfileRow(
                  'Status',
                  user?.status ?? '-',
                  Icons.check_circle_outline,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileRow(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20.0),
      child: Row(
        children: [
          Icon(icon, color: AppTheme.primaryColor, size: 20),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.textSecondaryColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showEditDurationDialog(Map<String, dynamic> req) {
    final currentMinutes = req['target_tat_minutes'] is int
        ? req['target_tat_minutes'] as int
        : int.tryParse(req['target_tat_minutes']?.toString() ?? '') ?? 0;

    final controller = TextEditingController(
      text: currentMinutes > 0 ? currentMinutes.toString() : '',
    );
    final formKey = GlobalKey<FormState>();
    final initialDuration = controller.text;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            DiscardDialogHelper.handleCancelOrDismiss(
              ctx,
              isDirty: controller.text.trim() != initialDuration.trim(),
            );
          },
          child: AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.logoRed.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.timer_outlined,
                    color: AppTheme.logoRed,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Edit Test Processing Duration',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        req['test_name'] ?? '',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            content: Form(
              key: formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Set the processing time (in minutes) for this test. The estimated completion time will be automatically recalculated based on working hours, lab queue, and resource availability.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    maxLength: 5,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Please enter duration in minutes';
                      }
                      final minutes = int.tryParse(v.trim());
                      if (minutes == null || minutes <= 0) {
                        return 'Must be a valid positive number';
                      }
                      if (minutes > 99999) {
                        return 'Duration cannot exceed 99,999 minutes';
                      }
                      return null;
                    },
                    decoration: const InputDecoration(
                      labelText: 'Duration (Minutes)',
                      hintText: 'e.g., 30, 60, 120',
                      border: OutlineInputBorder(),
                      isDense: true,
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'QUICK PRESETS',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _presetChip(ctx, controller, '15 mins', 15),
                      _presetChip(ctx, controller, '30 mins', 30),
                      _presetChip(ctx, controller, '45 mins', 45),
                      _presetChip(ctx, controller, '1 hr', 60),
                      _presetChip(ctx, controller, '2 hrs', 120),
                      _presetChip(ctx, controller, '4 hrs', 240),
                      _presetChip(ctx, controller, '24 hrs', 1440),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => DiscardDialogHelper.handleCancelOrDismiss(
                  ctx,
                  isDirty: controller.text.trim() != initialDuration.trim(),
                ),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: AppTheme.textSecondaryColor),
                ),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  final newMinutes = int.parse(controller.text.trim());
                  Navigator.pop(ctx);

                  try {
                    await _labController.updateLabRequest(
                      id: req['id'],
                      status: req['status'],
                      targetTatMinutes: newMinutes,
                      processingDurationMinutes: newMinutes,
                    );

                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Estimated duration updated successfully!',
                          ),
                          backgroundColor: Colors.green,
                        ),
                      );
                      _fetchData();
                    }
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Error updating duration: $e'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.logoRed,
                ),
                child: const Text(
                  'Save Changes',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _presetChip(
    BuildContext ctx,
    TextEditingController controller,
    String label,
    int value,
  ) {
    return InkWell(
      onTap: () {
        controller.text = value.toString();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimaryColor,
          ),
        ),
      ),
    );
  }

  void _showRescheduleDialog(Map<String, dynamic> req) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          title: const Text(
            'Manage Test Schedule',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                req['scheduled_start_override'] != null
                    ? 'Currently overridden to start on: ${DateFormat('dd-MMM-yyyy').format(DateTime.parse(req['scheduled_start_override']).toLocal())}'
                    : 'Currently scheduled dynamically based on queue position.',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.textSecondaryColor,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Do you want to override the start date for this test? Subsequent tests will slide accordingly.',
                style: TextStyle(fontSize: 13),
              ),
            ],
          ),
          actions: [
            if (req['scheduled_start_override'] != null)
              TextButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  try {
                    await _labController.updateLabRequest(
                      id: req['id'],
                      status: req['status'],
                      scheduledStartOverride: 'clear', // Clear override command
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Schedule override cleared!'),
                        backgroundColor: Colors.green,
                      ),
                    );
                    _fetchData();
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Error clearing override: $e'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  }
                },
                child: const Text(
                  'Clear Override',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppTheme.textSecondaryColor),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                final DateTime? pickedDate = await showDatePicker(
                  context: context,
                  initialDate: DateTime.now(),
                  firstDate: DateTime.now().subtract(const Duration(days: 30)),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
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
                if (pickedDate != null && mounted) {
                  try {
                    final String formattedDate = pickedDate
                        .toUtc()
                        .toIso8601String();
                    await _labController.updateLabRequest(
                      id: req['id'],
                      status: req['status'],
                      scheduledStartOverride: formattedDate,
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Test rescheduled to ${DateFormat('dd-MMM-yyyy').format(pickedDate)}',
                        ),
                        backgroundColor: Colors.green,
                      ),
                    );
                    _fetchData();
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Error rescheduling test: $e'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
              ),
              child: const Text(
                'Choose Date',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showWaitingResourcesDialog(String type) async {
    final isMachine = type == 'machine';
    final title = isMachine
        ? 'Tests Waiting for Machine'
        : 'Tests Waiting for Technician';
    final emptyMsg = isMachine
        ? 'No tests are currently waiting for a machine.'
        : 'No tests are currently waiting for a technician.';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: Row(
          children: [
            Icon(
              isMachine
                  ? Icons.settings_suggest_outlined
                  : Icons.person_off_outlined,
              color: isMachine ? Colors.teal : Colors.purple,
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: SizedBox(
          width: 560,
          height: 360,
          child: FutureBuilder(
            future: ApiService.get(
              '${ApiEndpoints.baseUrl}/lab/waiting-requests?type=$type',
            ),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError || snapshot.data == null) {
                return Center(child: Text('Unable to load $title.'));
              }
              final decoded = ApiService.decodeJsonResponse(snapshot.data!);
              final items = decoded['data'] is List
                  ? decoded['data'] as List
                  : <dynamic>[];
              if (items.isEmpty) {
                return Center(
                  child: Text(
                    emptyMsg,
                    style: const TextStyle(color: AppTheme.textSecondaryColor),
                  ),
                );
              }
              return ListView.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final item = items[index] as Map<String, dynamic>;
                  final assignName = isMachine
                      ? (item['assigned_machine_name'] ?? 'Unassigned')
                      : (item['assigned_technician_name'] ?? 'Unassigned');
                  final assignLabel = isMachine ? 'Machine' : 'Technician';
                  return ListTile(
                    dense: true,
                    title: Text(
                      '${item['test_name'] ?? '--'} • ${item['patient_name'] ?? 'Patient'} (${item['patient_display_id'] ?? item['patient_id'] ?? '--'})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    subtitle: Text(
                      'Status: ${item['status'] ?? '--'} • $assignLabel: $assignName${item['delay_reason'] != null && item['delay_reason'].toString().isNotEmpty ? ' • ${item['delay_reason']}' : ''}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  );
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _showMovedToTomorrowDialog() async {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Row(
          children: [
            Icon(Icons.next_plan_outlined, color: Colors.red),
            SizedBox(width: 8),
            Text(
              'Tests Moved to Tomorrow',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: SizedBox(
          width: 560,
          height: 360,
          child: FutureBuilder(
            future: ApiService.get('${ApiEndpoints.baseUrl}/lab/moved-to-tomorrow'),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError || snapshot.data == null) {
                return const Center(
                  child: Text('Unable to load moved-to-tomorrow tests.'),
                );
              }
              final decoded = ApiService.decodeJsonResponse(snapshot.data!);
              final items = decoded['data'] is List
                  ? decoded['data'] as List
                  : <dynamic>[];
              if (items.isEmpty) {
                return const Center(
                  child: Text(
                    'No tests are currently moved to tomorrow.',
                    style: TextStyle(color: AppTheme.textSecondaryColor),
                  ),
                );
              }
              return ListView.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final item = items[index] as Map<String, dynamic>;
                  final estRaw =
                      (item['estimated_completion_at'] ??
                              item['estimated_start_at'] ??
                              '')
                          .toString();
                  final estDt = DateTime.tryParse(estRaw)?.toLocal();
                  final estStr = estDt != null
                      ? DateFormat('dd MMM yyyy, hh:mm a').format(estDt)
                      : '--';
                  return ListTile(
                    dense: true,
                    title: Text(
                      '${item['test_name'] ?? '--'} • ${item['patient_name'] ?? 'Patient'} (${item['patient_display_id'] ?? item['patient_id'] ?? '--'})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    subtitle: Text(
                      'Scheduled: $estStr • Status: ${item['status'] ?? '--'}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  );
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showDelayDialog(Map<String, dynamic> req) {
    final controller = TextEditingController(text: req['delay_reason'] ?? '');
    final formKey = GlobalKey<FormState>();
    final initialReason = controller.text;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            DiscardDialogHelper.handleCancelOrDismiss(
              ctx,
              isDirty: controller.text.trim() != initialReason.trim(),
            );
          },
          child: AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: AppTheme.logoRed,
                  size: 28,
                ),
                SizedBox(width: 8),
                Text(
                  'Log Delay / Pause Reason',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            content: Form(
              key: formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Record the reason why this test is paused or delayed (e.g. machine breakdown, queue overload). This will notify the prescribing doctor and adjust calculations.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: controller,
                    maxLines: 3,
                    validator: (v) {
                      final trimmed = (v ?? '').trim();
                      if (trimmed.isEmpty) {
                        return 'Delay reason is required.';
                      }
                      if (!RegExp(r'\p{L}', unicode: true).hasMatch(trimmed)) {
                        return 'Please enter a valid delay reason containing at least one alphabetic character.';
                      }
                      return null;
                    },
                    decoration: const InputDecoration(
                      labelText: 'Delay Reason',
                      hintText: 'Describe the issue...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => DiscardDialogHelper.handleCancelOrDismiss(
                  ctx,
                  isDirty: controller.text.trim() != initialReason.trim(),
                ),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: AppTheme.textSecondaryColor),
                ),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  final reason = controller.text.trim();
                  Navigator.pop(ctx);

                  try {
                    await _labController.updateLabRequest(
                      id: req['id'],
                      status: req['status'],
                      delayReason: reason,
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Delay reason updated successfully!'),
                        backgroundColor: Colors.green,
                      ),
                    );
                    _fetchData();
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Error logging delay: $e'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.logoRed,
                ),
                child: const Text(
                  'Save Delay',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _resolveParameterStatus(Map<dynamic, dynamic> item) {
    final valStr = (item['value'] ?? item['result'] ?? '').toString().trim();
    final rangeStr = (item['reference_range'] ?? item['normal_range'] ?? '')
        .toString()
        .trim();
    if (valStr.isNotEmpty) {
      final bpMatch = RegExp(
        r'^(\d+(?:\.\d+)?)\s*\/\s*(\d+(?:\.\d+)?)(?:\s*mmhg)?$',
        caseSensitive: false,
      ).firstMatch(valStr);
      if (bpMatch != null) {
        final sys = double.tryParse(bpMatch.group(1)!);
        final dia = double.tryParse(bpMatch.group(2)!);
        if (sys != null && dia != null) {
          final twoBands = RegExp(
            r'(\d+(?:\.\d+)?)\s*[-–to]+\s*(\d+(?:\.\d+)?)',
            caseSensitive: false,
          ).allMatches(rangeStr).toList();
          if (twoBands.length >= 2) {
            final sLow = double.tryParse(twoBands[0].group(1)!);
            final sHigh = double.tryParse(twoBands[0].group(2)!);
            final dLow = double.tryParse(twoBands[1].group(1)!);
            final dHigh = double.tryParse(twoBands[1].group(2)!);
            if (sLow != null && sHigh != null && dLow != null && dHigh != null) {
              final sCritHigh = (sHigh + 40) > 180 ? (sHigh + 40) : 180.0;
              final dCritHigh = (dHigh + 30) > 120 ? (dHigh + 30) : 120.0;
              final sCritLow = (sLow * 0.7) < 70 ? (sLow * 0.7) : 70.0;
              final dCritLow = (dLow * 0.65) < 40 ? (dLow * 0.65) : 40.0;
              if (sys >= sCritHigh ||
                  dia >= dCritHigh ||
                  sys <= sCritLow ||
                  dia <= dCritLow) {
                return 'Critical';
              }
              if (sys > sHigh || dia > dHigh) return 'High';
              if (sys < sLow || dia < dLow) return 'Low';
              return 'Normal';
            }
          }
          if (sys >= 180 || dia >= 120 || sys <= 70 || dia <= 40) {
            return 'Critical';
          }
          if (sys > 129 || dia > 84) return 'High';
          if (sys < 90 || dia < 60) return 'Low';
          return 'Normal';
        }
      }
    }
    if (valStr.isNotEmpty && rangeStr.isNotEmpty) {
      final valNum = double.tryParse(valStr);
      if (valNum != null) {
        final bandMatch = RegExp(
          r'(-?\d+(?:\.\d+)?)\s*[-–to]+\s*(-?\d+(?:\.\d+)?)',
          caseSensitive: false,
        ).firstMatch(rangeStr);
        if (bandMatch != null) {
          final low = double.tryParse(bandMatch.group(1)!);
          final high = double.tryParse(bandMatch.group(2)!);
          if (low != null && high != null) {
            final span = (high - low) > 0 ? (high - low) : 0.0;
            final critMargin = span > 0 ? span * 0.5 : high.abs() * 0.25;
            if (valNum <= low - critMargin || valNum >= high + critMargin) {
              return 'Critical';
            }
            if (valNum < low) return 'Low';
            if (valNum > high) return 'High';
            return 'Normal';
          }
        }
        final ltMatch = RegExp(
          r'(?:^|[\s:])(?:(<=?)|up\s*to|below)\s*(-?\d+(?:\.\d+)?)',
          caseSensitive: false,
        ).firstMatch(rangeStr);
        if (ltMatch != null) {
          final op = ltMatch.group(1);
          final inclusive = op == '<=' || op == null;
          final max = double.tryParse(ltMatch.group(2)!);
          if (max != null) {
            if (max > 0 && valNum >= max * 1.5) return 'Critical';
            if (inclusive ? valNum > max : valNum >= max) return 'High';
            return 'Normal';
          }
        }
        final gtMatch = RegExp(
          r'(?:^|[\s:])(?:(>=?)|above)\s*(-?\d+(?:\.\d+)?)',
          caseSensitive: false,
        ).firstMatch(rangeStr);
        if (gtMatch != null) {
          final op = gtMatch.group(1);
          final inclusive = op == '>=' || op == null;
          final min = double.tryParse(gtMatch.group(2)!);
          if (min != null) {
            if (min > 0 && valNum <= min * 0.5) return 'Critical';
            if (inclusive ? valNum < min : valNum <= min) return 'Low';
            return 'Normal';
          }
        }
      } else {
        final vLower = valStr.toLowerCase();
        final rLower = rangeStr.toLowerCase();
        if (vLower.contains('critical') || vLower == 'panic') {
          return 'Critical';
        }
        const normalQuals = {
          'normal',
          'negative',
          'clear',
          'pale yellow',
          'non-reactive',
          'absent',
          'nil',
          'within normal limits',
          'wnl',
          'no growth',
          'sterile',
        };
        if (normalQuals.contains(rLower)) {
          return vLower == rLower ? 'Normal' : 'Abnormal';
        }
      }
    }
    final explicit = (item['status'] ?? item['flag'] ?? item['severity'] ?? '')
        .toString()
        .trim();
    if (explicit.isNotEmpty) {
      final lower = explicit.toLowerCase();
      if (lower.contains('critical') || lower == 'panic') return 'Critical';
      if (lower == 'high') return 'High';
      if (lower == 'low') return 'Low';
      if (['abnormal', 'positive', 'reactive'].contains(lower)) {
        return 'Abnormal';
      }
      if (lower == 'normal') return 'Normal';
    }
    return valStr.isNotEmpty ? 'Normal' : '';
  }

  Widget _buildParameterStatusBadge(String status) {
    if (status.isEmpty) return const SizedBox.shrink();
    Color color;
    Color bgColor;
    switch (status) {
      case 'Critical':
        color = Colors.red.shade900;
        bgColor = Colors.red.shade50;
        break;
      case 'High':
      case 'Low':
      case 'Abnormal':
        color = Colors.orange.shade900;
        bgColor = Colors.orange.shade50;
        break;
      default:
        color = Colors.green.shade900;
        bgColor = Colors.green.shade50;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  List<Map<String, String>> _withCalculatedStatuses(
    List<Map<String, String>> fields,
  ) {
    return fields.map((f) {
      final status = _resolveParameterStatus(f);
      return {
        ...f,
        if (status.isNotEmpty) 'status': status,
      };
    }).toList();
  }

  String _calculateOverallReportSeverity(Map<String, dynamic> req) {
    List<dynamic> list = [];
    final raw = req['result_details'];
    if (raw is List) {
      list = raw;
    } else if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) list = decoded;
      } catch (_) {}
    }
    if (list.isEmpty) {
      final stored = (req['report_severity'] ?? '').toString().trim();
      if (stored == 'Critical' || stored == 'Abnormal' || stored == 'Normal') {
        return stored;
      }
      return 'Normal';
    }

    bool hasAbnormal = false;
    for (final item in list) {
      if (item is! Map) continue;
      final status = _resolveParameterStatus(item);
      if (status == 'Critical') return 'Critical';
      if (status == 'High' || status == 'Low' || status == 'Abnormal') {
        hasAbnormal = true;
      }
    }
    return hasAbnormal ? 'Abnormal' : 'Normal';
  }

  Widget _buildReportSeverityBadge(String severity) {
    Color color;
    Color bgColor;
    switch (severity) {
      case 'Critical':
        color = Colors.red.shade900;
        bgColor = Colors.red.shade50;
        break;
      case 'Abnormal':
        color = Colors.orange.shade900;
        bgColor = Colors.orange.shade50;
        break;
      default:
        color = Colors.green.shade900;
        bgColor = Colors.green.shade50;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        'Severity: $severity',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _buildPriorityBadge(String? priority) {
    final cleanPriority = priority ?? 'Normal';
    Color color;
    Color bgColor;

    switch (cleanPriority) {
      case 'Emergency':
        color = Colors.red.shade900;
        bgColor = Colors.red.shade50;
        break;
      case 'Urgent':
        color = Colors.orange.shade900;
        bgColor = Colors.orange.shade50;
        break;
      default:
        color = Colors.green.shade900;
        bgColor = Colors.green.shade50;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        cleanPriority,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _buildCompletionStatusBadge(String? status) {
    final cleanStatus = status ?? 'On Time';
    Color color;
    Color bgColor;

    switch (cleanStatus) {
      case 'Delayed':
        color = Colors.red.shade900;
        bgColor = Colors.red.shade50;
        break;
      case 'Early':
        color = Colors.blue.shade900;
        bgColor = Colors.blue.shade50;
        break;
      default:
        color = Colors.green.shade900;
        bgColor = Colors.green.shade50;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        cleanStatus,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  String? _validateParameterName(String? v) {
    final trimmed = (v ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Parameter name is required.';
    }
    if (!RegExp(r'\p{L}', unicode: true).hasMatch(trimmed)) {
      if (RegExp(r'^[0-9\s.,+-]+$').hasMatch(trimmed) &&
          RegExp(r'[0-9]').hasMatch(trimmed)) {
        return 'Please enter a valid Parameter name. Numeric-only values are not allowed.';
      }
      return 'Please enter a valid Parameter name. Special characters alone are not allowed.';
    }
    return null;
  }

  String? _validateUnit(String? v) {
    final trimmed = (v ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Unit is required. Please enter the Unit before publishing the report.';
    }
    if (trimmed != '%' && !RegExp(r'\p{L}', unicode: true).hasMatch(trimmed)) {
      return 'Please enter a valid Unit. Numeric-only values are not allowed.';
    }
    return null;
  }

  String? _validateNormalRange(String? v) {
    final trimmed = (v ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Normal Range is required. Please enter the Normal Range.';
    }
    const qualitativeValues = {
      'normal',
      'negative',
      'positive',
      'clear',
      'pale yellow',
      'reactive',
      'non-reactive',
      'absent',
      'present',
      'nil',
    };
    if (qualitativeValues.contains(trimmed.toLowerCase())) {
      return null;
    }
    final rangeMatch = RegExp(
      r'^(\d+(?:\.\d+)?)\s*-\s*(\d+(?:\.\d+)?)$',
    ).firstMatch(trimmed);
    if (rangeMatch != null) {
      final minVal = double.tryParse(rangeMatch.group(1)!);
      final maxVal = double.tryParse(rangeMatch.group(2)!);
      if (minVal == null || maxVal == null || minVal > maxVal) {
        return 'Please enter a valid Normal Range. Use a valid numeric range format.';
      }
      return null;
    }
    if (RegExp(r'^(<=|>=|<|>)\s*\d+(?:\.\d+)?$').hasMatch(trimmed)) {
      return null;
    }
    // Support multi-part numeric clinical ranges like "13.0 - 17.0 (M), 12.0 - 16.0 (F)"
    if (RegExp(r'^[0-9a-zA-Z\s.,\-/<>=()]+$').hasMatch(trimmed) &&
        RegExp(
          r'(\d+(?:\.\d+)?\s*-\s*\d+(?:\.\d+)?|(?:<=|>=|<|>)\s*\d+(?:\.\d+)?)',
        ).hasMatch(trimmed)) {
      return null;
    }
    return 'Please enter a valid Normal Range. Use a valid numeric range format.';
  }

  void _showResultsEntryDialog(Map<String, dynamic> req) {
    final testName = req['test_name'] ?? '';
    final List<Map<String, String>> initialFields = [];

    // Check if result_details already exists in database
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

    final reqStatus = (req['status'] ?? '').toString().trim();
    final isSubmittedOrCompleted =
        reqStatus == 'Completed' || reqStatus == 'Pending Verification';

    if (resultsList.isNotEmpty) {
      for (final item in resultsList) {
        initialFields.add({
          'parameter': (item['parameter'] ?? '').toString(),
          'value': isSubmittedOrCompleted
              ? (item['value'] ?? '').toString()
              : '',
          'unit': (item['unit'] ?? '').toString(),
          'reference_range': (item['reference_range'] ?? '').toString(),
        });
      }
    } else {
      // Pre-populate fields based on test type
      if (testName.toString().contains('Complete Blood Count') ||
          testName.toString().contains('CBC')) {
        initialFields.addAll([
          {
            'parameter': 'Haemoglobin',
            'value': '',
            'unit': 'g/dL',
            'reference_range': '13.0 - 17.0 (M), 12.0 - 16.0 (F)',
          },
          {
            'parameter': 'WBC Count',
            'value': '',
            'unit': 'cells/uL',
            'reference_range': '4000 - 11000',
          },
          {
            'parameter': 'RBC Count',
            'value': '',
            'unit': 'million/uL',
            'reference_range': '4.0 - 5.5',
          },
          {
            'parameter': 'Platelets',
            'value': '',
            'unit': 'cells/uL',
            'reference_range': '150000 - 450000',
          },
          {
            'parameter': 'PCV / Hematocrit',
            'value': '',
            'unit': '%',
            'reference_range': '36 - 50',
          },
        ]);
      } else if (testName.toString().contains('Lipid')) {
        initialFields.addAll([
          {
            'parameter': 'Total Cholesterol',
            'value': '',
            'unit': 'mg/dL',
            'reference_range': '< 200',
          },
          {
            'parameter': 'Triglycerides',
            'value': '',
            'unit': 'mg/dL',
            'reference_range': '< 150',
          },
          {
            'parameter': 'HDL Cholesterol',
            'value': '',
            'unit': 'mg/dL',
            'reference_range': '> 40',
          },
          {
            'parameter': 'LDL Cholesterol',
            'value': '',
            'unit': 'mg/dL',
            'reference_range': '< 100',
          },
        ]);
      } else if (testName.toString().contains('Thyroid') ||
          testName.toString().contains('TSH')) {
        initialFields.addAll([
          {
            'parameter': 'TSH (Thyroid Stimulating Hormone)',
            'value': '',
            'unit': 'uIU/mL',
            'reference_range': '0.45 - 4.5',
          },
          {
            'parameter': 'Free T4',
            'value': '',
            'unit': 'ng/dL',
            'reference_range': '0.8 - 1.8',
          },
          {
            'parameter': 'Free T3',
            'value': '',
            'unit': 'pg/mL',
            'reference_range': '2.3 - 4.2',
          },
        ]);
      } else if (testName.toString().contains('Urinalysis') ||
          testName.toString().contains('Urine')) {
        initialFields.addAll([
          {
            'parameter': 'Color',
            'value': '',
            'unit': '',
            'reference_range': 'Pale Yellow',
          },
          {
            'parameter': 'Appearance',
            'value': '',
            'unit': '',
            'reference_range': 'Clear',
          },
          {
            'parameter': 'pH',
            'value': '',
            'unit': '',
            'reference_range': '4.5 - 8.0',
          },
          {
            'parameter': 'Specific Gravity',
            'value': '',
            'unit': '',
            'reference_range': '1.005 - 1.030',
          },
          {
            'parameter': 'Protein',
            'value': '',
            'unit': '',
            'reference_range': 'Negative',
          },
          {
            'parameter': 'Glucose',
            'value': '',
            'unit': '',
            'reference_range': 'Negative',
          },
        ]);
      } else if (testName.toString().toLowerCase().contains('metabolic') ||
          testName.toString().toLowerCase().contains('bmp')) {
        initialFields.addAll([
          {
            'parameter': 'Glucose (Fasting)',
            'value': '',
            'unit': 'mg/dL',
            'reference_range': '70 - 100',
          },
          {
            'parameter': 'Blood Urea Nitrogen (BUN)',
            'value': '',
            'unit': 'mg/dL',
            'reference_range': '7 - 20',
          },
          {
            'parameter': 'Serum Creatinine',
            'value': '',
            'unit': 'mg/dL',
            'reference_range': '0.7 - 1.3',
          },
          {
            'parameter': 'Sodium (Na+)',
            'value': '',
            'unit': 'mEq/L',
            'reference_range': '135 - 145',
          },
          {
            'parameter': 'Potassium (K+)',
            'value': '',
            'unit': 'mEq/L',
            'reference_range': '3.5 - 5.0',
          },
          {
            'parameter': 'Calcium',
            'value': '',
            'unit': 'mg/dL',
            'reference_range': '8.5 - 10.2',
          },
        ]);
      } else if (testName.toString().toLowerCase().contains('sugar') ||
          testName.toString().toLowerCase().contains('glucose') ||
          testName.toString().toLowerCase().contains('fbs') ||
          testName.toString().toLowerCase().contains('rbs') ||
          testName.toString().toLowerCase().contains('ppbs')) {
        initialFields.addAll([
          {
            'parameter': 'Blood Glucose',
            'value': '',
            'unit': 'mg/dL',
            'reference_range': '70 - 110',
          },
        ]);
      } else if (testName.toString().toLowerCase().contains('liver') ||
          testName.toString().toLowerCase().contains('lft')) {
        initialFields.addAll([
          {
            'parameter': 'Total Bilirubin',
            'value': '',
            'unit': 'mg/dL',
            'reference_range': '0.1 - 1.2',
          },
          {
            'parameter': 'SGOT (AST)',
            'value': '',
            'unit': 'U/L',
            'reference_range': '10 - 40',
          },
          {
            'parameter': 'SGPT (ALT)',
            'value': '',
            'unit': 'U/L',
            'reference_range': '7 - 56',
          },
          {
            'parameter': 'Alkaline Phosphatase (ALP)',
            'value': '',
            'unit': 'U/L',
            'reference_range': '44 - 147',
          },
        ]);
      } else if (testName.toString().toLowerCase().contains('renal') ||
          testName.toString().toLowerCase().contains('kidney') ||
          testName.toString().toLowerCase().contains('rft') ||
          testName.toString().toLowerCase().contains('kft')) {
        initialFields.addAll([
          {
            'parameter': 'Blood Urea',
            'value': '',
            'unit': 'mg/dL',
            'reference_range': '15 - 40',
          },
          {
            'parameter': 'Serum Creatinine',
            'value': '',
            'unit': 'mg/dL',
            'reference_range': '0.7 - 1.3',
          },
          {
            'parameter': 'Uric Acid',
            'value': '',
            'unit': 'mg/dL',
            'reference_range': '3.5 - 7.2',
          },
        ]);
      } else if (testName.toString().toLowerCase().contains('culture')) {
        initialFields.addAll([
          {
            'parameter': 'Organism Isolated',
            'value': '',
            'unit': 'CFU/mL',
            'reference_range': 'Negative',
          },
        ]);
      } else if (testName.toString().toLowerCase().contains('x-ray') ||
          testName.toString().toLowerCase().contains('xray') ||
          testName.toString().toLowerCase().contains('ultrasound') ||
          testName.toString().toLowerCase().contains('mri') ||
          testName.toString().toLowerCase().contains('scan') ||
          testName.toString().toLowerCase().contains('image') ||
          testName.toString().toLowerCase().contains('usg')) {
        initialFields.addAll([
          {
            'parameter': 'Radiology Finding',
            'value': '',
            'unit': '',
            'reference_range': 'Normal',
          },
          {
            'parameter': 'Impression',
            'value': '',
            'unit': '',
            'reference_range': 'Normal',
          },
        ]);
      } else {
        // Default dynamic single field (leave reference_range blank so status labels are not pre-filled)
        initialFields.add({
          'parameter': testName.toString().trim().isNotEmpty
              ? testName.toString().trim()
              : 'Parameter',
          'value': '',
          'unit': '',
          'reference_range': '',
        });
      }
    }

    final rawExistingAttachment =
        req['attachment_url']?.toString().trim() ?? '';
    final isExistingAutoPdf =
        rawExistingAttachment.contains('/lab_reports/lab_report_') ||
        rawExistingAttachment.toLowerCase().endsWith('/pdf');
    String uploadedAttachmentUrl =
        (_isRealAttachmentUrl(rawExistingAttachment) && !isExistingAutoPdf)
        ? rawExistingAttachment
        : '';
    final String initialAttachmentUrl = uploadedAttachmentUrl;
    List<int>? selectedFileBytes;
    String? selectedFileName;
    String? selectedFileSize;
    bool isSubmitting = false;
    bool isPreviewingPdf = false;

    final remarksController = TextEditingController(text: req['remarks'] ?? '');
    final formKey = GlobalKey<FormState>();
    final machineName = _getMachineName(testName);
    int machineFetchCount = 0;
    bool isMachineFetching = false;
    final initialResultsSnapshot = jsonEncode(initialFields);
    final initialRemarks = remarksController.text;
    bool isDirty() {
      return remarksController.text != initialRemarks ||
          uploadedAttachmentUrl != initialAttachmentUrl ||
          selectedFileBytes != null ||
          jsonEncode(initialFields) != initialResultsSnapshot;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final screenWidth = MediaQuery.of(context).size.width;
            final isMobile = screenWidth < 700;

            return PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, result) {
                if (didPop) return;
                DiscardDialogHelper.handleCancelOrDismiss(
                  ctx,
                  isDirty: isDirty(),
                );
              },
              child: AlertDialog(
                backgroundColor: Colors.white,
                surfaceTintColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                insetPadding: EdgeInsets.symmetric(
                  horizontal: isMobile ? 14 : 32,
                  vertical: 24,
                ),
                titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
                title: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.biotech_outlined,
                        color: AppTheme.primaryColor,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Enter Test Results',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${req['test_name']} • Patient: ${req['patient_name']}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                content: SizedBox(
                  width: isMobile ? double.maxFinite : 650,
                  child: Form(
                    key: formKey,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'TEST VALUES',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primaryColor,
                                    ),
                                  ),
                                  if (initialFields.any(
                                    (f) => (f['value'] ?? '')
                                        .toString()
                                        .trim()
                                        .isNotEmpty,
                                  )) ...[
                                    const SizedBox(width: 8),
                                    _buildReportSeverityBadge(
                                      _calculateOverallReportSeverity({
                                        'result_details': initialFields,
                                      }),
                                    ),
                                  ],
                                ],
                              ),
                              if (isMachineFetching)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const SizedBox(
                                      width: 12,
                                      height: 12,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                              AppTheme.primaryColor,
                                            ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Connecting to $machineName...',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.textSecondaryColor,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ],
                                )
                              else
                                TextButton.icon(
                                  onPressed: () async {
                                    final messenger = ScaffoldMessenger.of(
                                      context,
                                    );
                                    setDialogState(() {
                                      isMachineFetching = true;
                                    });
                                    await Future.delayed(
                                      const Duration(seconds: 1),
                                    );
                                    _simulateMachineFetch(initialFields);
                                    setDialogState(() {
                                      machineFetchCount++;
                                      isMachineFetching = false;
                                    });
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Imported results from $machineName analyzer successfully!',
                                        ),
                                        backgroundColor: Colors.green,
                                      ),
                                    );
                                  },
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppTheme.primaryColor,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  icon: const Icon(
                                    Icons.settings_input_component,
                                    size: 14,
                                  ),
                                  label: const Text(
                                    'Fetch from Machine',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ListView.builder(
                            key: ValueKey('list_$machineFetchCount'),
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: initialFields.length,
                            itemBuilder: (context, fIdx) {
                              final field = initialFields[fIdx];
                              if (isMobile) {
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppTheme.backgroundColor,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: TextFormField(
                                              initialValue: field['parameter'],
                                              onChanged: (v) {
                                                field['parameter'] = v;
                                                setDialogState(() {});
                                              },
                                              maxLength: 50,
                                              autovalidateMode: AutovalidateMode
                                                  .onUserInteraction,
                                              validator: _validateParameterName,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.bold,
                                              ),
                                              decoration: const InputDecoration(
                                                isDense: true,
                                                labelText: 'Parameter *',
                                                filled: true,
                                                fillColor: Colors.white,
                                                border: OutlineInputBorder(),
                                                counterText: '',
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          IconButton(
                                            icon: const Icon(
                                              Icons.delete_outline,
                                              color: AppTheme.dangerColor,
                                              size: 20,
                                            ),
                                            tooltip: 'Delete Parameter',
                                            padding: EdgeInsets.zero,
                                            constraints: const BoxConstraints(),
                                            onPressed: () {
                                              initialFields.removeAt(fIdx);
                                              setDialogState(() {});
                                            },
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Expanded(
                                            flex: 3,
                                            child: TextFormField(
                                              key: ValueKey(
                                                'obs_m_${fIdx}_$machineFetchCount',
                                              ),
                                              initialValue: field['value'],
                                              onChanged: (v) {
                                                field['value'] = v;
                                                setDialogState(() {});
                                              },
                                              maxLength: _getMaxLength(
                                                field['parameter'] ?? '',
                                              ),
                                              keyboardType:
                                                  _isNumericField(
                                                    field['parameter'] ?? '',
                                                  )
                                                  ? const TextInputType.numberWithOptions(
                                                      decimal: true,
                                                    )
                                                  : TextInputType.text,
                                              inputFormatters:
                                                  _isNumericField(
                                                    field['parameter'] ?? '',
                                                  )
                                                  ? [
                                                      FilteringTextInputFormatter.allow(
                                                        RegExp(r'[0-9.]'),
                                                      ),
                                                    ]
                                                  : null,
                                              validator: (v) {
                                                if (v == null ||
                                                    v.trim().isEmpty) {
                                                  final param =
                                                      (field['parameter'] ?? '')
                                                          .trim();
                                                  if (param.isEmpty ||
                                                      param.toLowerCase() ==
                                                          'new parameter') {
                                                    return 'Please enter value';
                                                  }
                                                  return 'Please enter $param';
                                                }
                                                if (_isNumericField(
                                                  field['parameter'] ?? '',
                                                )) {
                                                  final numValue =
                                                      double.tryParse(v.trim());
                                                  if (numValue == null) {
                                                    return 'Must be numeric';
                                                  }
                                                }
                                                return null;
                                              },
                                              style: const TextStyle(
                                                fontSize: 13,
                                              ),
                                              decoration: const InputDecoration(
                                                isDense: true,
                                                labelText: 'Observed *',
                                                filled: true,
                                                fillColor: Colors.white,
                                                border: OutlineInputBorder(),
                                                counterText: '',
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            flex: 2,
                                            child: TextFormField(
                                              initialValue: field['unit'],
                                              onChanged: (v) =>
                                                  field['unit'] = v,
                                              maxLength: 20,
                                              autovalidateMode: AutovalidateMode
                                                  .onUserInteraction,
                                              validator: _validateUnit,
                                              style: const TextStyle(
                                                fontSize: 12,
                                              ),
                                              decoration: const InputDecoration(
                                                isDense: true,
                                                labelText: 'Unit *',
                                                filled: true,
                                                fillColor: Colors.white,
                                                border: OutlineInputBorder(),
                                                counterText: '',
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      TextFormField(
                                        initialValue: field['reference_range'],
                                        onChanged: (v) {
                                          field['reference_range'] = v;
                                          setDialogState(() {});
                                        },
                                        maxLength: 50,
                                        autovalidateMode:
                                            AutovalidateMode.onUserInteraction,
                                        validator: _validateNormalRange,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.textSecondaryColor,
                                        ),
                                        decoration: const InputDecoration(
                                          isDense: true,
                                          labelText: 'Normal Range *',
                                          filled: true,
                                          fillColor: Colors.white,
                                          border: OutlineInputBorder(),
                                          counterText: '',
                                        ),
                                      ),
                                      if (_resolveParameterStatus(
                                        field,
                                      ).isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            const Text(
                                              'Status: ',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color:
                                                    AppTheme.textSecondaryColor,
                                              ),
                                            ),
                                            _buildParameterStatusBadge(
                                              _resolveParameterStatus(field),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              }

                              return Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.backgroundColor,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: TextFormField(
                                        initialValue: field['parameter'],
                                        onChanged: (v) {
                                          field['parameter'] = v;
                                          setDialogState(() {});
                                        },
                                        maxLength: 50,
                                        autovalidateMode:
                                            AutovalidateMode.onUserInteraction,
                                        validator: _validateParameterName,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        decoration: const InputDecoration(
                                          isDense: true,
                                          labelText: 'Parameter *',
                                          filled: true,
                                          fillColor: Colors.white,
                                          border: OutlineInputBorder(),
                                          counterText: '',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 2,
                                      child: TextFormField(
                                        key: ValueKey(
                                          'obs_d_${fIdx}_$machineFetchCount',
                                        ),
                                        initialValue: field['value'],
                                        onChanged: (v) {
                                          field['value'] = v;
                                          setDialogState(() {});
                                        },
                                        maxLength: _getMaxLength(
                                          field['parameter'] ?? '',
                                        ),
                                        keyboardType:
                                            _isNumericField(
                                              field['parameter'] ?? '',
                                            )
                                            ? const TextInputType.numberWithOptions(
                                                decimal: true,
                                              )
                                            : TextInputType.text,
                                        inputFormatters:
                                            _isNumericField(
                                              field['parameter'] ?? '',
                                            )
                                            ? [
                                                FilteringTextInputFormatter.allow(
                                                  RegExp(r'[0-9.]'),
                                                ),
                                              ]
                                            : null,
                                        validator: (v) {
                                          if (v == null || v.trim().isEmpty) {
                                            final param =
                                                (field['parameter'] ?? '')
                                                    .trim();
                                            if (param.isEmpty ||
                                                param.toLowerCase() ==
                                                    'new parameter') {
                                              return 'Please enter observed value';
                                            }
                                            return 'Please enter $param';
                                          }
                                          if (_isNumericField(
                                            field['parameter'] ?? '',
                                          )) {
                                            final numValue = double.tryParse(
                                              v.trim(),
                                            );
                                            if (numValue == null) {
                                              return 'Must be numeric';
                                            }
                                          }
                                          return null;
                                        },
                                        style: const TextStyle(fontSize: 13),
                                        decoration: const InputDecoration(
                                          isDense: true,
                                          labelText: 'Observed',
                                          filled: true,
                                          fillColor: Colors.white,
                                          border: OutlineInputBorder(),
                                          counterText: '',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 1,
                                      child: TextFormField(
                                        initialValue: field['unit'],
                                        onChanged: (v) => field['unit'] = v,
                                        maxLength: 20,
                                        autovalidateMode: AutovalidateMode
                                            .onUserInteraction,
                                        validator: _validateUnit,
                                        style: const TextStyle(fontSize: 12),
                                        decoration: const InputDecoration(
                                          isDense: true,
                                          labelText: 'Unit *',
                                          filled: true,
                                          fillColor: Colors.white,
                                          border: OutlineInputBorder(),
                                          counterText: '',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 2,
                                      child: TextFormField(
                                        initialValue: field['reference_range'],
                                        onChanged: (v) {
                                          field['reference_range'] = v;
                                          setDialogState(() {});
                                        },
                                        maxLength: 50,
                                        autovalidateMode:
                                            AutovalidateMode.onUserInteraction,
                                        validator: _validateNormalRange,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.textSecondaryColor,
                                        ),
                                        decoration: const InputDecoration(
                                          isDense: true,
                                          labelText: 'Normal Range *',
                                          filled: true,
                                          fillColor: Colors.white,
                                          border: OutlineInputBorder(),
                                          counterText: '',
                                        ),
                                      ),
                                    ),
                                    if (_resolveParameterStatus(
                                      field,
                                    ).isNotEmpty) ...[
                                      const SizedBox(width: 6),
                                      _buildParameterStatusBadge(
                                        _resolveParameterStatus(field),
                                      ),
                                    ],
                                    IconButton(
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        color: Colors.red,
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        initialFields.removeAt(fIdx);
                                        setDialogState(() {});
                                      },
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () {
                              initialFields.add({
                                'parameter': 'New Parameter',
                                'value': '',
                                'unit': '',
                                'reference_range': '',
                              });
                              setDialogState(() {});
                            },
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Add Test Parameter Row'),
                          ),
                          const SizedBox(height: 24),
                          const Text(
                            'REMARKS & REPORT DOCUMENT',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: remarksController,
                            maxLines: 2,
                            maxLength: 250,
                            decoration: InputDecoration(
                              isDense: true,
                              labelText: 'Observation Remarks',
                              filled: true,
                              fillColor: AppTheme.backgroundColor,
                              border: const OutlineInputBorder(
                                borderSide: BorderSide.none,
                              ),
                              counterText: '',
                            ),
                          ),
                          const SizedBox(height: 12),
                          Builder(
                            builder: (_) {
                              Future<void> pickReportFile() async {
                                final messenger = ScaffoldMessenger.of(context);
                                try {
                                  final result = await FilePicker.platform
                                      .pickFiles(
                                        type: FileType.custom,
                                        allowedExtensions: [
                                          'pdf',
                                          'jpg',
                                          'jpeg',
                                          'png',
                                        ],
                                        withData: true,
                                      );
                                  if (result == null || result.files.isEmpty)
                                    return;
                                  final picked = result.files.first;
                                  final ext =
                                      (picked.extension ??
                                              picked.name.split('.').last)
                                          .toLowerCase();
                                  if (![
                                    'pdf',
                                    'jpg',
                                    'jpeg',
                                    'png',
                                  ].contains(ext)) {
                                    messenger.showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Only PDF, JPG, JPEG, and PNG files are supported.',
                                        ),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                    return;
                                  }
                                  final bytes = picked.bytes;
                                  if (bytes == null || bytes.isEmpty) {
                                    messenger.showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Unable to read selected file bytes.',
                                        ),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                    return;
                                  }
                                  if (bytes.length > 10 * 1024 * 1024) {
                                    messenger.showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'File exceeds 10 MB limit. Please select a smaller file.',
                                        ),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                    return;
                                  }
                                  setDialogState(() {
                                    selectedFileBytes = bytes;
                                    selectedFileName = picked.name;
                                    selectedFileSize = _formatUploadFileSize(
                                      bytes.length,
                                    );
                                  });
                                } catch (e) {
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Text('Error selecting file: $e'),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                }
                              }

                              final hasLocalFile =
                                  selectedFileBytes != null &&
                                  selectedFileName != null;
                              final hasSavedFile =
                                  !hasLocalFile &&
                                  uploadedAttachmentUrl.isNotEmpty;
                              final activeName = hasLocalFile
                                  ? selectedFileName!
                                  : (hasSavedFile
                                        ? _extractAttachmentFileName(
                                            uploadedAttachmentUrl,
                                          )
                                        : '');
                              final isImg = _isImageAttachment(activeName);

                              Future<void> previewAutoPdf() async {
                                if (isPreviewingPdf || isSubmitting) return;
                                final messenger = ScaffoldMessenger.of(context);
                                setDialogState(() => isPreviewingPdf = true);
                                try {
                                  final currentUser = Provider.of<AuthProvider>(
                                    context,
                                    listen: false,
                                  ).user;
                                  final pdfBytes = await _labController
                                      .previewLabReportPdf(
                                        id: req['id'],
                                        resultDetails: initialFields,
                                        remarks: remarksController.text.trim(),
                                        processedByName: currentUser?.fullname,
                                      );
                                  if (!context.mounted) return;
                                  final previewName =
                                      '${(req['test_name'] ?? 'Lab').toString().replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')}_Report_${req['id']}.pdf';
                                  showDocumentViewer(
                                    context,
                                    '',
                                    '${req['test_name'] ?? 'Lab'} Report Preview',
                                    bytes: pdfBytes,
                                    fileName: previewName,
                                  );
                                } catch (e) {
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Error generating PDF preview: $e',
                                      ),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                } finally {
                                  if (context.mounted) {
                                    setDialogState(
                                      () => isPreviewingPdf = false,
                                    );
                                  }
                                }
                              }

                              final viewPdfButton = OutlinedButton.icon(
                                onPressed: (isSubmitting || isPreviewingPdf)
                                    ? null
                                    : previewAutoPdf,
                                icon: isPreviewingPdf
                                    ? const SizedBox(
                                        width: 13,
                                        height: 13,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.visibility_outlined,
                                        size: 15,
                                      ),
                                label: Text(
                                  isPreviewingPdf
                                      ? 'Generating...'
                                      : 'View PDF',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppTheme.primaryColor,
                                  backgroundColor: AppTheme.primaryColor
                                      .withOpacity(0.06),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 0,
                                  ),
                                  minimumSize: const Size(0, 34),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  side: BorderSide(
                                    color: AppTheme.primaryColor.withOpacity(
                                      0.5,
                                    ),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              );

                              final customFileButton = OutlinedButton.icon(
                                onPressed: isSubmitting ? null : pickReportFile,
                                icon: const Icon(Icons.attach_file, size: 14),
                                label: const Text(
                                  'Custom File',
                                  style: TextStyle(fontSize: 11.5),
                                ),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 0,
                                  ),
                                  minimumSize: const Size(0, 34),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  side: BorderSide(
                                    color: AppTheme.primaryColor.withOpacity(
                                      0.4,
                                    ),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              );

                              return Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppTheme.backgroundColor,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: (hasLocalFile || hasSavedFile)
                                        ? AppTheme.primaryColor.withOpacity(
                                            0.45,
                                          )
                                        : AppTheme.borderColor,
                                  ),
                                ),
                                child: (!hasLocalFile && !hasSavedFile)
                                    ? Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.all(
                                                  10,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: AppTheme.primaryColor
                                                      .withOpacity(0.1),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: const Icon(
                                                  Icons.picture_as_pdf_rounded,
                                                  color: AppTheme.primaryColor,
                                                  size: 20,
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              const Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      'Auto-Generate Lab Report PDF',
                                                      style: TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: AppTheme
                                                            .textPrimaryColor,
                                                      ),
                                                    ),
                                                    SizedBox(height: 2),
                                                    Text(
                                                      'A formatted hospital PDF will be created automatically from the entered test values on submit.',
                                                      style: TextStyle(
                                                        fontSize: 11.5,
                                                        color: AppTheme
                                                            .textSecondaryColor,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              if (!isMobile) ...[
                                                const SizedBox(width: 10),
                                                viewPdfButton,
                                                const SizedBox(width: 8),
                                                customFileButton,
                                              ],
                                            ],
                                          ),
                                          if (isMobile) ...[
                                            const SizedBox(height: 10),
                                            Wrap(
                                              spacing: 8,
                                              runSpacing: 8,
                                              children: [
                                                viewPdfButton,
                                                customFileButton,
                                              ],
                                            ),
                                          ],
                                        ],
                                      )
                                    : Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(9),
                                            decoration: BoxDecoration(
                                              color:
                                                  (isImg
                                                          ? AppTheme
                                                                .primaryColor
                                                          : AppTheme.logoRed)
                                                      .withOpacity(0.1),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Icon(
                                              isImg
                                                  ? Icons.image_outlined
                                                  : Icons
                                                        .picture_as_pdf_rounded,
                                              color: isImg
                                                  ? AppTheme.primaryColor
                                                  : AppTheme.logoRed,
                                              size: 20,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  activeName,
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppTheme
                                                        .textPrimaryColor,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  hasLocalFile
                                                      ? '${selectedFileSize ?? ''} • Ready to upload'
                                                      : 'Uploaded report file',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: hasLocalFile
                                                        ? AppTheme.primaryColor
                                                        : Colors.green.shade700,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          TextButton.icon(
                                            onPressed: () {
                                              if (hasLocalFile) {
                                                showDocumentViewer(
                                                  context,
                                                  '',
                                                  activeName,
                                                  bytes: selectedFileBytes,
                                                  fileName: activeName,
                                                );
                                              } else {
                                                showDocumentViewer(
                                                  context,
                                                  uploadedAttachmentUrl,
                                                  '${req['test_name'] ?? 'Lab'} Report',
                                                  fileName: activeName,
                                                );
                                              }
                                            },
                                            icon: const Icon(
                                              Icons.visibility_outlined,
                                              size: 15,
                                            ),
                                            label: const Text(
                                              'Preview',
                                              style: TextStyle(fontSize: 12),
                                            ),
                                            style: TextButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 4,
                                                  ),
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: 'Replace file',
                                            icon: const Icon(
                                              Icons.swap_horiz,
                                              size: 18,
                                              color: AppTheme.primaryColor,
                                            ),
                                            onPressed: isSubmitting
                                                ? null
                                                : pickReportFile,
                                            padding: const EdgeInsets.all(6),
                                            constraints: const BoxConstraints(),
                                          ),
                                          IconButton(
                                            tooltip: 'Remove file',
                                            icon: const Icon(
                                              Icons.close,
                                              size: 18,
                                              color: AppTheme.dangerColor,
                                            ),
                                            onPressed: isSubmitting
                                                ? null
                                                : () {
                                                    setDialogState(() {
                                                      selectedFileBytes = null;
                                                      selectedFileName = null;
                                                      selectedFileSize = null;
                                                      uploadedAttachmentUrl =
                                                          '';
                                                    });
                                                  },
                                            padding: const EdgeInsets.all(6),
                                            constraints: const BoxConstraints(),
                                          ),
                                        ],
                                      ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                actions: [
                  OutlinedButton(
                    onPressed: isSubmitting
                        ? null
                        : () => DiscardDialogHelper.handleCancelOrDismiss(
                            ctx,
                            isDirty: isDirty(),
                          ),
                    style: AppTheme.cancelButton,
                    child: const Text('Cancel'),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.deepPurple,
                      side: const BorderSide(color: Colors.deepPurple),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            if (!formKey.currentState!.validate()) return;
                            final navigator = Navigator.of(ctx);
                            final messenger = ScaffoldMessenger.of(context);
                            final user = Provider.of<AuthProvider>(
                              context,
                              listen: false,
                            ).user;

                            setDialogState(() => isSubmitting = true);
                            try {
                              String finalAttachmentUrl = uploadedAttachmentUrl;
                              if (selectedFileBytes != null &&
                                  selectedFileName != null) {
                                final uploadedUrl =
                                    await MediaService.uploadToCloudinary(
                                      fileBytes: selectedFileBytes!,
                                      fileName: selectedFileName!,
                                      folder: 'lab_reports',
                                    );
                                if (uploadedUrl == null ||
                                    uploadedUrl.trim().isEmpty) {
                                  throw Exception(
                                    'Upload succeeded without returning a file URL',
                                  );
                                }
                                finalAttachmentUrl = uploadedUrl.trim();
                              }

                              await _labController.updateLabRequest(
                                id: req['id'],
                                status: 'Pending Verification',
                                resultDetails: _withCalculatedStatuses(
                                  initialFields,
                                ),
                                remarks: remarksController.text.trim(),
                                attachmentUrl: finalAttachmentUrl,
                                processedBy: user?.id,
                              );
                              navigator.pop();
                              messenger.showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Results saved for verification',
                                  ),
                                  backgroundColor: Colors.deepPurple,
                                ),
                              );
                              _fetchData();
                            } catch (e) {
                              setDialogState(() => isSubmitting = false);
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text('Error saving results: $e'),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          },
                    child: const Text('Save for Verification'),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            if (!formKey.currentState!.validate()) return;
                            final navigator = Navigator.of(ctx);
                            final messenger = ScaffoldMessenger.of(context);
                            final user = Provider.of<AuthProvider>(
                              context,
                              listen: false,
                            ).user;

                            setDialogState(() => isSubmitting = true);
                            try {
                              String finalAttachmentUrl = uploadedAttachmentUrl;
                              if (selectedFileBytes != null &&
                                  selectedFileName != null) {
                                final uploadedUrl =
                                    await MediaService.uploadToCloudinary(
                                      fileBytes: selectedFileBytes!,
                                      fileName: selectedFileName!,
                                      folder: 'lab_reports',
                                    );
                                if (uploadedUrl == null ||
                                    uploadedUrl.trim().isEmpty) {
                                  throw Exception(
                                    'Upload succeeded without returning a file URL',
                                  );
                                }
                                finalAttachmentUrl = uploadedUrl.trim();
                              }

                              await _labController.updateLabRequest(
                                id: req['id'],
                                status: 'Completed',
                                resultDetails: _withCalculatedStatuses(
                                  initialFields,
                                ),
                                remarks: remarksController.text.trim(),
                                attachmentUrl: finalAttachmentUrl,
                                processedBy: user?.id,
                                verifiedBy: user?.id,
                                verifiedByName: user?.fullname,
                              );
                              if (_inspectedSample != null &&
                                  _inspectedSample!['id'] == req['id']) {
                                setState(() {
                                  _inspectedSample = {
                                    ..._inspectedSample!,
                                    'status': 'Completed',
                                    'sample_status': 'Completed',
                                  };
                                });
                              }
                              navigator.pop();
                              messenger.showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Lab report verified and published successfully',
                                  ),
                                  backgroundColor: Colors.green,
                                ),
                              );
                              _fetchData();
                            } catch (e) {
                              setDialogState(() => isSubmitting = false);
                              messenger.showSnackBar(
                                SnackBar(
                                  content: Text('Error saving results: $e'),
                                  backgroundColor: Colors.red,
                                ),
                              );
                            }
                          },
                    child: isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          )
                        : const Text(
                            'Verify & Publish Report',
                            style: TextStyle(color: Colors.white),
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

  bool _isRealAttachmentUrl(String? raw) {
    final lower = (raw ?? '').trim().toLowerCase();
    return lower.startsWith('http://') ||
        lower.startsWith('https://') ||
        lower.startsWith('/assets/') ||
        lower.startsWith('/api/') ||
        lower.startsWith('data:');
  }

  bool _isImageAttachment(String? raw) {
    final target = (raw ?? '').trim().split('?').first.toLowerCase();
    return target.endsWith('.jpg') ||
        target.endsWith('.jpeg') ||
        target.endsWith('.png') ||
        target.endsWith('.gif') ||
        target.endsWith('.webp');
  }

  String _extractAttachmentFileName(
    String raw, {
    Map<String, dynamic>? fallbackReq,
  }) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final uri = Uri.tryParse(trimmed);
    String name = (uri != null && uri.pathSegments.isNotEmpty)
        ? uri.pathSegments.last
        : trimmed;
    if (name.toLowerCase() == 'pdf') {
      final safeTest = (fallbackReq?['test_name'] ?? 'Lab')
          .toString()
          .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      return '${safeTest}_Report_${fallbackReq?['id'] ?? ''}.pdf';
    }
    try {
      name = Uri.decodeComponent(name);
    } catch (_) {}
    return name.replaceFirst(RegExp(r'^\d{10,}_'), '');
  }

  String _formatUploadFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  bool _isNumericField(String parameterName) {
    final name = parameterName.toLowerCase().trim();
    if (name.isEmpty) return true;
    const textParams = [
      'color',
      'appearance',
      'protein',
      'glucose',
      'finding',
      'impression',
      'remark',
      'result',
      'status',
      'culture',
      'organism',
      'growth',
      'epithelial',
      'pus cells',
      'rbcs',
    ];
    for (var param in textParams) {
      if (name.contains(param)) {
        return false;
      }
    }
    return true;
  }

  int _getMaxLength(String parameterName) {
    final name = parameterName.toLowerCase().trim();
    if (!_isNumericField(name)) {
      return 250;
    }
    if (name.contains('platelet')) {
      return 6;
    }
    return 5;
  }

  String _formatDate(String? dbDateStr) {
    if (dbDateStr == null || dbDateStr.isEmpty) return '-';
    try {
      final dt = DateTime.parse(dbDateStr).toLocal();
      return DateFormat('dd-MMM-yyyy hh:mm a').format(dt);
    } catch (_) {
      return dbDateStr;
    }
  }

  String _getMachineName(String testName) {
    final lower = testName.toLowerCase();
    if (lower.contains('complete blood count') || lower.contains('cbc')) {
      return 'Mindray BC-5000 Hematology';
    } else if (lower.contains('lipid') ||
        lower.contains('thyroid') ||
        lower.contains('tsh') ||
        lower.contains('metabolic')) {
      return 'Cobas c311 Biochemistry';
    } else if (lower.contains('urinalysis') || lower.contains('urine')) {
      return 'Sysmex UC-3500 Urine';
    } else if (lower.contains('x-ray') ||
        lower.contains('xray') ||
        lower.contains('ultrasound') ||
        lower.contains('mri') ||
        lower.contains('scan') ||
        lower.contains('image') ||
        lower.contains('usg')) {
      return 'GE PACS DICOM Imaging';
    }
    return 'Lab Analyzer';
  }

  void _simulateMachineFetch(List<Map<String, String>> fields) {
    for (final field in fields) {
      final param = (field['parameter'] ?? '').toLowerCase();
      if (param.contains('haemoglobin') || param.contains('hemoglobin')) {
        field['value'] = '14.5';
      } else if (param.contains('wbc')) {
        field['value'] = '6800';
      } else if (param.contains('rbc')) {
        field['value'] = '4.75';
      } else if (param.contains('platelets')) {
        field['value'] = '275000';
      } else if (param.contains('pcv') || param.contains('hematocrit')) {
        field['value'] = '41.8';
      } else if (param.contains('total cholesterol')) {
        field['value'] = '188';
      } else if (param.contains('triglycerides')) {
        field['value'] = '125';
      } else if (param.contains('hdl')) {
        field['value'] = '48';
      } else if (param.contains('ldl')) {
        field['value'] = '98';
      } else if (param.contains('tsh')) {
        field['value'] = '2.34';
      } else if (param.contains('free t4')) {
        field['value'] = '1.18';
      } else if (param.contains('free t3')) {
        field['value'] = '2.95';
      } else if (param.contains('color')) {
        field['value'] = 'Pale Yellow';
      } else if (param.contains('appearance')) {
        field['value'] = 'Clear';
      } else if (param.contains('ph')) {
        field['value'] = '6.0';
      } else if (param.contains('specific gravity')) {
        field['value'] = '1.012';
      } else if (param.contains('protein')) {
        field['value'] = 'Negative';
      } else if (param.contains('glucose')) {
        field['value'] = 'Negative';
      } else if (param.contains('finding')) {
        field['value'] =
            'Lungs clear. No focal consolidation, effusion or pneumothorax.';
      } else if (param.contains('impression')) {
        field['value'] = 'No active cardiopulmonary disease.';
      } else if (param.contains('observation')) {
        field['value'] = 'Normal';
      } else {
        field['value'] = 'Normal';
      }
    }
  }

  Widget _buildResourcesView(bool isMobile) {
    return LabResourcesManagementWidget(isMobile: isMobile);
  }

  Widget _buildTechniciansListCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor.withOpacity(0.5)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.people_outline,
                color: AppTheme.primaryColor,
                size: 20,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Technicians Shift Status',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
            ],
          ),
          const Divider(height: 14, color: AppTheme.borderColor),
          if (_technicians.isEmpty)
            const Center(child: Text('No technician data loaded.'))
          else
            ListView.separated(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _technicians.length,
              separatorBuilder: (ctx, idx) =>
                  const Divider(height: 20, color: AppTheme.borderColor),
              itemBuilder: (ctx, idx) {
                final tech = _technicians[idx];
                final List testTypes = tech['assigned_test_types'] is String
                    ? json.decode(tech['assigned_test_types'])
                    : (tech['assigned_test_types'] ?? []);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tech['name'] ?? '',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                'ID: ${tech['employee_id']} • Shift: ${tech['shift_start']}-${tech['shift_end']}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        DropdownButtonHideUnderline(
                          child: Container(
                            height: 32,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: _getTechStatusColor(
                                tech['status'],
                              ).withOpacity(0.08),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: _getTechStatusColor(
                                  tech['status'],
                                ).withOpacity(0.3),
                                width: 0.5,
                              ),
                            ),
                            child: DropdownButton<String>(
                              value: tech['status'] ?? 'Available',
                              icon: Icon(
                                Icons.arrow_drop_down,
                                size: 16,
                                color: _getTechStatusColor(tech['status']),
                              ),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: _getTechStatusColor(tech['status']),
                              ),
                              onChanged: (newStatus) async {
                                if (newStatus != null) {
                                  try {
                                    await _labController.updateTechnicianStatus(
                                      id: tech['id'],
                                      status: newStatus,
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          '${tech['name']} status updated to $newStatus',
                                        ),
                                        backgroundColor: Colors.green,
                                      ),
                                    );
                                    _fetchData();
                                  } catch (e) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Error: $e'),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                  }
                                }
                              },
                              items:
                                  [
                                    'Available',
                                    'Busy',
                                    'On Leave',
                                    'Sick Leave',
                                    'Training',
                                  ].map((st) {
                                    return DropdownMenuItem<String>(
                                      value: st,
                                      child: Text(st),
                                    );
                                  }).toList(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: testTypes.map<Widget>((tt) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Text(
                            tt.toString(),
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Color _getTechStatusColor(String? status) {
    switch (status) {
      case 'Available':
        return Colors.green;
      case 'Busy':
        return Colors.orange;
      case 'On Leave':
      case 'Sick Leave':
        return Colors.red;
      case 'Training':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }

  Widget _buildMachinesListCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor.withOpacity(0.5)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.settings_outlined,
                color: AppTheme.primaryColor,
                size: 20,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Analyzer Equipment Operating Status',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
            ],
          ),
          const Divider(height: 14, color: AppTheme.borderColor),
          if (_machines.isEmpty)
            const Center(child: Text('No machine data loaded.'))
          else
            ListView.separated(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _machines.length,
              separatorBuilder: (ctx, idx) =>
                  const Divider(height: 20, color: AppTheme.borderColor),
              itemBuilder: (ctx, idx) {
                final mach = _machines[idx];
                final List supported = mach['supported_test_types'] is String
                    ? json.decode(mach['supported_test_types'])
                    : (mach['supported_test_types'] ?? []);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                mach['name'] ?? '',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                'Type: ${mach['machine_type']} • Capacity: ${mach['daily_capacity'] ?? 'Unlimited'}/day',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        DropdownButtonHideUnderline(
                          child: Container(
                            height: 32,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: _getMachineStatusColor(
                                mach['status'],
                              ).withOpacity(0.08),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: _getMachineStatusColor(
                                  mach['status'],
                                ).withOpacity(0.3),
                                width: 0.5,
                              ),
                            ),
                            child: DropdownButton<String>(
                              value: mach['status'] ?? 'Active',
                              icon: Icon(
                                Icons.arrow_drop_down,
                                size: 16,
                                color: _getMachineStatusColor(mach['status']),
                              ),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: _getMachineStatusColor(mach['status']),
                              ),
                              onChanged: (newStatus) async {
                                if (newStatus != null) {
                                  try {
                                    await _labController.updateMachineStatus(
                                      id: mach['id'],
                                      status: newStatus,
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          '${mach['name']} status updated to $newStatus',
                                        ),
                                        backgroundColor: Colors.green,
                                      ),
                                    );
                                    _fetchData();
                                  } catch (e) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Error: $e'),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                  }
                                }
                              },
                              items:
                                  [
                                    'Active',
                                    'Busy',
                                    'Maintenance',
                                    'Breakdown',
                                    'Calibration',
                                  ].map((st) {
                                    return DropdownMenuItem<String>(
                                      value: st,
                                      child: Text(st),
                                    );
                                  }).toList(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: supported.map<Widget>((tt) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Text(
                            tt.toString(),
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Color _getMachineStatusColor(String? status) {
    switch (status) {
      case 'Active':
        return Colors.green;
      case 'Busy':
        return Colors.orange;
      case 'Maintenance':
        return Colors.blue;
      case 'Breakdown':
        return Colors.red;
      case 'Calibration':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }

  // ===========================================================================
  // SAMPLE TRACKING & BARCODE WORKFLOW
  // ===========================================================================

  static const List<String> _sampleTrackingStages = [
    'Sample Received',
    'Sample Verified',
    'Process Started',
    'Sample Rejected',
  ];

  String _normalizeSampleStage(String raw) {
    switch (raw.trim()) {
      case 'Fees Payment Pending':
      case 'Payment Pending':
        return 'Fees Payment Pending';
      case 'Ordered':
      case 'Barcode Generated':
      case 'Sample Collection Pending':
      case 'Sample Collection Started':
      case '':
        return 'Sample Collection Pending';
      case 'Collected':
      case 'Sample Collected':
        return 'Sample Collected';
      case 'In Transit':
      case 'Sample Dispatched to Lab':
      case 'Received in Lab':
      case 'Sample Received':
        return 'Sample Received';
      case 'Sample Verified':
        return 'Sample Verified';
      case 'Sample Accepted':
      case 'Process Started':
      case 'Processing':
      case 'Processing Started':
      case 'Processing Completed':
      case 'Result Entered':
        return 'Process Started';
      case 'Completed':
      case 'Report Verified':
      case 'Report Finalized':
        return 'Completed';
      case 'Rejected':
      case 'Sample Rejected':
        return 'Sample Rejected';
      default:
        return raw.trim();
    }
  }

  void _replaceLabRequestInList(Map<String, dynamic> updated) {
    final targetId = updated['id'];
    if (targetId == null) return;
    setState(() {
      final idx = _labRequests.indexWhere((r) => r['id'] == targetId);
      if (idx >= 0) {
        _labRequests[idx] = updated;
      } else {
        _labRequests.insert(0, updated);
      }
      if (_inspectedSample != null && _inspectedSample!['id'] == targetId) {
        _inspectedSample = updated;
      }
      _selectedSampleId = targetId is int
          ? targetId
          : int.tryParse(targetId.toString());
    });
  }

  Future<void> _lookupBarcode() async {
    final code = _barcodeLookupController.text.trim();
    if (code.isEmpty) {
      setState(() {
        _lastScanError = 'Enter or scan a specimen barcode (e.g. SMP-20261204-00001).';
        _lastScannedPatient = null;
      });
      return;
    }

    setState(() {
      _isMutatingSample = true;
      _isLookingUpBarcode = true;
      _lastScanError = null;
      _lastScannedPatient = null;
      _inspectedSample = null;
      _selectedSampleId = null;
    });
    try {
      final user = Provider.of<AuthProvider>(context, listen: false).user;
      final res = await _labController.lookupBarcodeDetails(
        code,
        inspectorName: user?.fullname,
      );
      if (!mounted) return;
      final scanType = (res['scan_type'] ?? 'sample').toString();
      final pt = res['patient'] is Map
          ? Map<String, dynamic>.from(res['patient'])
          : null;
      final foundRaw = res['data'] is Map
          ? Map<String, dynamic>.from(res['data'])
          : null;
      if (res['is_dispatched'] != true && res['is_rejected'] != true) {
        setState(() {
          _isMutatingSample = false;
          _isLookingUpBarcode = false;
          _selectedSampleId = null;
          _inspectedSample = null;
          _lastScannedPatient = null;
          _lastScanError =
              'Sample Not Dispatched — Nurse must dispatch this sample before Lab verification.';
        });
        return;
      }
      Map<String, dynamic>? found = foundRaw;
      if (found != null && pt != null) {
        found = {
          ...found,
          if ((found['patient_display_id'] ?? '').toString().trim().isEmpty &&
              pt['patient_id'] != null)
            'patient_display_id': pt['patient_id'],
          if ((found['patient_name'] ?? '').toString().trim().isEmpty &&
              pt['name'] != null)
            'patient_name': pt['name'],
          if (found['patient_age'] == null && pt['age'] != null)
            'patient_age': pt['age'],
          if ((found['patient_gender'] ?? '').toString().trim().isEmpty &&
              pt['gender'] != null)
            'patient_gender': pt['gender'],
          if ((found['patient_phone'] ?? '').toString().trim().isEmpty &&
              pt['phone'] != null)
            'patient_phone': pt['phone'],
          if ((found['department'] ?? '').toString().trim().isEmpty &&
              pt['department'] != null)
            'department': pt['department'],
        };
      }
      final rawMatches = res['matches'] is List ? (res['matches'] as List) : const [];
      for (final m in rawMatches) {
        if (m is Map) {
          var mMap = Map<String, dynamic>.from(m);
          if (pt != null) {
            mMap = {
              ...mMap,
              if ((mMap['patient_display_id'] ?? '').toString().trim().isEmpty &&
                  pt['patient_id'] != null)
                'patient_display_id': pt['patient_id'],
              if ((mMap['patient_name'] ?? '').toString().trim().isEmpty &&
                  pt['name'] != null)
                'patient_name': pt['name'],
              if (mMap['patient_age'] == null && pt['age'] != null)
                'patient_age': pt['age'],
              if ((mMap['patient_gender'] ?? '').toString().trim().isEmpty &&
                  pt['gender'] != null)
                'patient_gender': pt['gender'],
              if ((mMap['patient_phone'] ?? '').toString().trim().isEmpty &&
                  pt['phone'] != null)
                'patient_phone': pt['phone'],
              if ((mMap['department'] ?? '').toString().trim().isEmpty &&
                  pt['department'] != null)
                'department': pt['department'],
            };
          }
          _replaceLabRequestInList(mMap);
        }
      }
      if (found != null) {
        _replaceLabRequestInList(found);
        setState(() => _inspectedSample = found);
      } else {
        setState(() {
          _selectedSampleId = null;
          _inspectedSample = null;
        });
      }
      final searchTxt = scanType == 'patient'
          ? (pt?['patient_id']?.toString() ?? pt?['name']?.toString() ?? code)
          : '';
      setState(() {
        _sampleStageFilter = 'All';
        _sampleSourceFilter = 'All';
        _sampleSearchQuery = searchTxt.toLowerCase();
        _sampleSearchController.text = searchTxt;
        _lastScannedPatient = pt;
        _lastScanError = null;
        _isMutatingSample = false;
        _isLookingUpBarcode = false;
      });
      final msg = scanType == 'patient'
          ? 'Patient Scanned: ${pt?['name'] ?? 'Patient'} (${pt?['patient_id'] ?? code}) • ${(res['matches'] as List?)?.length ?? 0} Lab Order(s)'
          : 'Found ${found?['sample_barcode'] ?? 'Req #${found?['id']}'} — ${found?['patient_name'] ?? ''} (${found?['sample_status'] ?? ''})';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.green),
      );
    } catch (e) {
      if (!mounted) return;
      final errMsg = e.toString().replaceAll('Exception: ', '');
      setState(() {
        _isMutatingSample = false;
        _isLookingUpBarcode = false;
        _selectedSampleId = null;
        _lastScannedPatient = null;
        _lastScanError = errMsg;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errMsg), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _quickAdvanceSampleStage(
    Map<String, dynamic> sample,
    String nextStage, {
    String? notes,
  }) async {
    final reqId = sample['id'] is int
        ? sample['id'] as int
        : int.tryParse(sample['id']?.toString() ?? '');
    if (reqId == null) return;

    final user = Provider.of<AuthProvider>(context, listen: false).user;
    setState(() => _isMutatingSample = true);
    try {
      final updated = await _labController.updateSampleTracking(
        requestId: reqId,
        sampleStatus: nextStage,
        actorName: user?.fullname,
        collectedBy: nextStage == 'Collected' ? user?.fullname : null,
        notes: notes,
      );
      await _fetchData();
      if (!mounted) return;
      _replaceLabRequestInList(updated);
      setState(() => _isMutatingSample = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Sample moved to "$nextStage"'),
          backgroundColor: nextStage == 'Rejected'
              ? Colors.orange.shade800
              : Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isMutatingSample = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating sample: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showUpdateSampleStageDialog(Map<String, dynamic> sample) {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    final reqId = sample['id'] is int
        ? sample['id'] as int
        : int.tryParse(sample['id']?.toString() ?? '');
    if (reqId == null) return;

    String selectedStage = _normalizeSampleStage(
      (sample['sample_status'] ?? 'Sample Collection Pending').toString(),
    );
    if (!_sampleTrackingStages.contains(selectedStage)) {
      selectedStage = 'Sample Collection Pending';
    }

    final sampleTypeCtrl = TextEditingController(
      text: (sample['sample_type'] ?? 'Serum').toString(),
    );
    final containerCtrl = TextEditingController(
      text: (sample['container_type'] ?? 'Gold/Yellow Top (SST)').toString(),
    );
    final locationCtrl = TextEditingController(
      text: (sample['sample_location'] ?? 'Phlebotomy Bay').toString(),
    );
    final collectedByCtrl = TextEditingController(
      text: (sample['collected_by'] ?? user?.fullname ?? '').toString(),
    );
    final notesCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.qr_code_scanner_rounded,
                  color: AppTheme.primaryColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Update Sample Tracking',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${sample['patient_name']} • ${sample['test_name']}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomDropdownSearch(
                      label: 'Tracking Stage',
                      hint: 'Select tracking stage',
                      dropdownItems: _sampleTrackingStages,
                      value: selectedStage,
                      requiredMark: true,
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Please select a tracking stage'
                          : null,
                      onChanged: (val) {
                        if (val != null && val.trim().isNotEmpty) {
                          setDialogState(() {
                            selectedStage = val;
                            if (val == 'In Transit') {
                              locationCtrl.text = 'Specimen Transport';
                            } else if (val == 'Received in Lab') {
                              locationCtrl.text = 'Lab Receiving Desk';
                            } else if (val == 'Processing') {
                              locationCtrl.text = 'Analyzer Bench';
                            }
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: sampleTypeCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Specimen Type',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Required'
                                : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: containerCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Container / Tube',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: locationCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Current Bench / Location',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: collectedByCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Collected / Handled By',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: notesCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText:
                            (selectedStage == 'Rejected' ||
                                selectedStage == 'Sample Rejected')
                            ? 'Rejection Reason *'
                            : 'Custody Notes (Optional)',
                        hintText:
                            (selectedStage == 'Rejected' ||
                                selectedStage == 'Sample Rejected')
                            ? 'e.g. Hemolyzed sample, insufficient volume...'
                            : 'Condition, cold-chain or handoff remarks...',
                        border: const OutlineInputBorder(),
                      ),
                      validator: (v) {
                        if ((selectedStage == 'Rejected' ||
                                selectedStage == 'Sample Rejected') &&
                            (v == null || v.trim().isEmpty)) {
                          return 'Please provide a rejection reason';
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
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppTheme.textSecondaryColor),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                Navigator.of(ctx).pop();
                setState(() => _isMutatingSample = true);
                try {
                  final updated = await _labController.updateSampleTracking(
                    requestId: reqId,
                    sampleStatus: selectedStage,
                    sampleType: sampleTypeCtrl.text.trim(),
                    containerType: containerCtrl.text.trim(),
                    sampleLocation: locationCtrl.text.trim(),
                    collectedBy: collectedByCtrl.text.trim(),
                    actorName: user?.fullname,
                    notes: notesCtrl.text.trim(),
                  );
                  await _fetchData();
                  if (!mounted) return;
                  _replaceLabRequestInList(updated);
                  setState(() => _isMutatingSample = false);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Sample updated to $selectedStage'),
                      backgroundColor: Colors.green,
                    ),
                  );
                } catch (e) {
                  if (!mounted) return;
                  setState(() => _isMutatingSample = false);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Update error: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Save Tracking Update'),
            ),
          ],
        ),
      ),
    );
  }

  Color _sampleStageColor(String stage) {
    switch (stage) {
      case 'Completed':
        return const Color(0xFF16A34A);
      case 'Process Started':
      case 'Processing':
        return const Color(0xFF7C3AED);
      case 'Sample Verified':
      case 'Sample Received':
      case 'Received in Lab':
        return const Color(0xFF0284C7);
      case 'Sample Collected':
      case 'Collected':
        return AppTheme.secondaryColor;
      case 'Sample Rejected':
      case 'Rejected':
        return Colors.red;
      case 'Fees Payment Pending':
        return const Color(0xFFD97706);
      case 'Sample Collection Pending':
      case 'Barcode Generated':
        return const Color(0xFF0D9488);
      case 'Rejected':
        return AppTheme.dangerColor;
      default:
        return const Color(0xFFD97706);
    }
  }

  Widget _buildSampleStatusBadge(String stage) {
    final color = _sampleStageColor(stage);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        stage,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  String _effectiveSampleStage(Map<String, dynamic> req) {
    final explicit = (req['sample_status'] ?? '').toString().trim();
    if (explicit.isNotEmpty) {
      final norm = _normalizeSampleStage(explicit);
      if (norm == 'Sample Collection Pending' && !_isLabPaymentCleared(req)) {
        return 'Fees Payment Pending';
      }
      return norm;
    }
    final st = (req['status'] ?? '').toString().trim();
    if (st == 'Completed') return 'Completed';
    if (st == 'Sample Collected') return 'Sample Collected';
    if (st == 'Fees Payment Pending' || !_isLabPaymentCleared(req)) {
      return 'Fees Payment Pending';
    }
    return 'Sample Collection Pending';
  }

  bool _isSampleDispatchedForVerification(Map<String, dynamic> req) {
    return _effectiveSampleStage(req) == 'Sample Received';
  }

  bool _isSampleVerifiedOnly(Map<String, dynamic> req) {
    return _effectiveSampleStage(req) == 'Sample Verified';
  }

  bool _isSampleVerifiedAndAccepted(Map<String, dynamic> req) {
    final st = _effectiveSampleStage(req);
    return st == 'Process Started' || st == 'Completed';
  }

  String? _nextRecommendedStage(String currentStage) {
    switch (currentStage) {
      case 'Sample Received':
      case 'Received in Lab':
      case 'Sample Dispatched to Lab':
      case 'In Transit':
        return 'Sample Verified';
      case 'Sample Verified':
        return 'Sample Accepted';
      default:
        return null;
    }
  }

  bool _isSampleDispatchedOrBeyond(Map<String, dynamic> s) {
    final reqStatus = (s['status'] ?? '').toString().trim();
    final st = _effectiveSampleStage(s);
    if (reqStatus == 'Completed' || st == 'Completed') return false;
    if ((s['nurse_dispatch_status'] ?? '').toString() == 'Dispatched') {
      return true;
    }
    return st == 'Sample Received' ||
        st == 'Sample Verified' ||
        st == 'Process Started' ||
        st == 'Sample Rejected';
  }

  Widget _buildSampleTrackingView(bool isMobile) {
    final samples = _labRequests.where(_isSampleDispatchedOrBeyond).toList();
    final awaitingBarcodeCount = samples
        .where(
          (s) =>
              (s['sample_barcode'] ?? '').toString().trim().isEmpty &&
              _effectiveSampleStage(s) != 'Completed',
        )
        .length;
    final collectedOrTransitCount = samples.where((s) {
      final st = _effectiveSampleStage(s);
      return st == 'Sample Collected' || st == 'Sample Received';
    }).length;
    final inLabCount = samples.where((s) {
      final st = _effectiveSampleStage(s);
      return st == 'Sample Received' ||
          st == 'Sample Verified' ||
          st == 'Process Started';
    }).length;
    final completedCount = samples
        .where((s) => _effectiveSampleStage(s) == 'Completed')
        .length;

    final filtered = samples.where((s) {
      final st = _effectiveSampleStage(s);
      if (_sampleStageFilter != 'All' && st != _sampleStageFilter) return false;
      final src = (s['order_source'] ?? 'OPD').toString().toUpperCase();
      if (_sampleSourceFilter != 'All' && src != _sampleSourceFilter)
        return false;
      if (_sampleSearchQuery.isNotEmpty) {
        final q = _sampleSearchQuery;
        final barcode = (s['sample_barcode'] ?? '').toString().toLowerCase();
        final pt = (s['patient_name'] ?? '').toString().toLowerCase();
        final pid = (s['patient_display_id'] ?? '').toString().toLowerCase();
        final test = (s['test_name'] ?? '').toString().toLowerCase();
        final sType = (s['sample_type'] ?? '').toString().toLowerCase();
        if (!barcode.contains(q) &&
            !pt.contains(q) &&
            !pid.contains(q) &&
            !test.contains(q) &&
            !sType.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    Map<String, dynamic>? selectedSample = _inspectedSample;

    int countForStage(String stage) {
      if (stage == 'All') return samples.length;
      return samples.where((s) => _effectiveSampleStage(s) == stage).length;
    }

    return RefreshIndicator(
      onRefresh: _fetchRequests,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(isMobile ? 14 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Title & Bulk Action Bar
            if (isMobile)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Sample Tracking',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Track specimen collection, processing stages, and laboratory chain of custody',
                    style: TextStyle(
                      color: AppTheme.textSecondaryColor,
                      fontSize: 13,
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sample Tracking',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Track specimen collection, processing stages, and laboratory chain of custody',
                          style: TextStyle(
                            color: AppTheme.textSecondaryColor,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: _isLoadingRequests ? null : _fetchRequests,
                    icon: const Icon(Icons.refresh_rounded, size: 17),
                    label: const Text('Refresh'),
                  ),
                ],
              ),

            const SizedBox(height: 18),

            // Summary KPI Strip
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth > 900
                    ? 4
                    : constraints.maxWidth > 540
                    ? 2
                    : 2;
                const spacing = 12.0;
                final tileW =
                    (constraints.maxWidth - spacing * (cols - 1)) / cols;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    _sampleSummaryKpi(
                      tileW,
                      'Total Samples',
                      '${samples.length}',
                      Icons.biotech_outlined,
                      AppTheme.primaryColor,
                    ),
                    _sampleSummaryKpi(
                      tileW,
                      'Collected / Transit',
                      '$collectedOrTransitCount',
                      Icons.local_shipping_outlined,
                      AppTheme.secondaryColor,
                    ),
                    _sampleSummaryKpi(
                      tileW,
                      'In Lab / Processing',
                      '$inLabCount',
                      Icons.precision_manufacturing_outlined,
                      const Color(0xFF7C3AED),
                    ),
                    _sampleSummaryKpi(
                      tileW,
                      'Completed',
                      '$completedCount',
                      Icons.check_circle_outline,
                      const Color(0xFF16A34A),
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 16),

            // Scanner Lookup + Filter Controls Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isMobile) ...[
                    _buildBarcodeScanInput(),
                    const SizedBox(height: 10),
                    _buildSampleFilterSearchField(),
                  ] else
                    Row(
                      children: [
                        Expanded(flex: 5, child: _buildBarcodeScanInput()),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 4,
                          child: _buildSampleFilterSearchField(),
                        ),
                        const SizedBox(width: 12),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(value: 'All', label: Text('All')),
                            ButtonSegment(value: 'OPD', label: Text('OPD')),
                            ButtonSegment(value: 'IPD', label: Text('IPD')),
                          ],
                          selected: {_sampleSourceFilter},
                          onSelectionChanged: (val) {
                            setState(() => _sampleSourceFilter = val.first);
                          },
                        ),
                      ],
                    ),
                  if (isMobile) ...[
                    const SizedBox(height: 10),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'All', label: Text('All')),
                        ButtonSegment(value: 'OPD', label: Text('OPD')),
                        ButtonSegment(value: 'IPD', label: Text('IPD')),
                      ],
                      selected: {_sampleSourceFilter},
                      onSelectionChanged: (val) {
                        setState(() => _sampleSourceFilter = val.first);
                      },
                    ),
                  ],
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ['All', ..._sampleTrackingStages].map((stage) {
                        final isSel = _sampleStageFilter == stage;
                        final cnt = countForStage(stage);
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: InkWell(
                            onTap: () =>
                                setState(() => _sampleStageFilter = stage),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: isSel
                                    ? AppTheme.primaryColor
                                    : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isSel
                                      ? AppTheme.primaryColor
                                      : AppTheme.borderColor,
                                ),
                              ),
                              child: Text(
                                '$stage ($cnt)',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isSel
                                      ? Colors.white
                                      : AppTheme.textPrimaryColor,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            if (_isLookingUpBarcode)
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_lastScanError != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: Colors.red.shade700, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _lastScanError!,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.red.shade800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Master-Detail Sample List + Specimen Inspector
            if (_isLoadingRequests && samples.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (filtered.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  vertical: 44,
                  horizontal: 20,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.borderColor),
                ),
                child: const Column(
                  children: [
                    Icon(
                      Icons.qr_code_scanner_rounded,
                      size: 46,
                      color: AppTheme.textSecondaryColor,
                    ),
                    SizedBox(height: 10),
                    Text(
                      'No matching laboratory samples',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Try clearing filters or ordering new laboratory tests.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              )
            else if (isMobile) ...[
              if (selectedSample != null)
                _buildSampleInspectorPanel(selectedSample)
              else
                _buildSampleInspectorEmptyPrompt(),
              const SizedBox(height: 14),
              ...filtered.map(
                (s) => _buildSampleListCard(
                  s,
                  isSelected:
                      selectedSample != null && s['id'] == selectedSample['id'],
                  onTap: () => setState(() {
                    _selectedSampleId = s['id'] as int?;
                    _inspectedSample = s;
                  }),
                ),
              ),
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      children: filtered
                          .map(
                            (s) => _buildSampleListCard(
                              s,
                              isSelected:
                                  selectedSample != null &&
                                  s['id'] == selectedSample['id'],
                              onTap: () => setState(() {
                                _selectedSampleId = s['id'] as int?;
                                _inspectedSample = s;
                              }),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    flex: 2,
                    child: selectedSample != null
                        ? _buildSampleInspectorPanel(selectedSample)
                        : _buildSampleInspectorEmptyPrompt(),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _sampleSummaryKpi(
    double width,
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.textSecondaryColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBarcodeScanInput() {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 40,
            child: TextField(
              controller: _barcodeLookupController,
              onSubmitted: (_) {
                _barcodeScanDebounce?.cancel();
                _lookupBarcode();
              },
              onChanged: (val) {
                _barcodeScanDebounce?.cancel();
                final trimmed = val.trim();
                final isCompleteBarcode = RegExp(
                  r'^(SMP-\d{8}-\d{4,}|SPMC-PT-\d{2}-\d{3,})$',
                  caseSensitive: false,
                ).hasMatch(trimmed);
                if (isCompleteBarcode) {
                  _barcodeScanDebounce = Timer(
                    const Duration(milliseconds: 350),
                    () {
                      if (mounted &&
                          _barcodeLookupController.text.trim() == trimmed &&
                          !_isMutatingSample) {
                        _lookupBarcode();
                      }
                    },
                  );
                }
              },
              style: const TextStyle(fontSize: 13, fontFamily: 'monospace'),
              decoration: InputDecoration(
                hintText: 'Scan or enter barcode (e.g. SMP-20261204-00001)...',
                hintStyle: const TextStyle(fontSize: 12.5, fontFamily: ''),
                prefixIcon: const Icon(
                  Icons.qr_code_scanner_rounded,
                  size: 18,
                  color: AppTheme.primaryColor,
                ),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: AppTheme.borderColor),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 40,
          child: ElevatedButton.icon(
            onPressed: _isMutatingSample
                ? null
                : () {
                    _barcodeScanDebounce?.cancel();
                    _lookupBarcode();
                  },
            icon: const Icon(Icons.search_rounded, size: 16),
            label: const Text('Search'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.secondaryColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSampleFilterSearchField() {
    return SizedBox(
      height: 40,
      child: TextField(
        controller: _sampleSearchController,
        onChanged: (v) =>
            setState(() => _sampleSearchQuery = v.trim().toLowerCase()),
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          hintText: 'Filter by patient, test, specimen...',
          hintStyle: const TextStyle(fontSize: 12.5),
          prefixIcon: const Icon(Icons.filter_list_rounded, size: 18),
          suffixIcon: _sampleSearchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close, size: 16),
                  onPressed: () {
                    _sampleSearchController.clear();
                    setState(() => _sampleSearchQuery = '');
                  },
                )
              : null,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppTheme.borderColor),
          ),
        ),
      ),
    );
  }

  Widget _buildSampleListCard(
    Map<String, dynamic> s, {
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final stage = _effectiveSampleStage(s);
    final barcode = (s['sample_barcode'] ?? '').toString().trim();
    final hasBarcode = barcode.isNotEmpty;
    final sampleType = (s['sample_type'] ?? 'Serum').toString();
    final container = (s['container_type'] ?? 'Standard Tube').toString();
    final location = (s['sample_location'] ?? 'Laboratory').toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? AppTheme.primaryColor : AppTheme.borderColor,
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
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: _sampleStageColor(stage).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.science_outlined,
                        color: _sampleStageColor(stage),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s['test_name']?.toString() ?? 'Lab Test',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${s['patient_name'] ?? 'Patient'} (${s['patient_display_id'] ?? '--'}) • ${s['order_source'] ?? 'OPD'}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _buildSampleStatusBadge(stage),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _sampleMetaPill(Icons.water_drop_outlined, sampleType),
                    _sampleMetaPill(Icons.inventory_2_outlined, container),
                    _sampleMetaPill(Icons.location_on_outlined, location),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Ordered: ${_formatDate(s['created_at'])}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.textSecondaryColor,
                        ),
                      ),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (_isSampleDispatchedForVerification(s))
                            ElevatedButton.icon(
                              onPressed: _isMutatingSample
                                  ? null
                                  : () => _quickAdvanceSampleStage(
                                      s,
                                      'Sample Verified',
                                    ),
                              icon: const Icon(
                                Icons.verified_user_outlined,
                                size: 14,
                              ),
                              label: const Text(
                                'Verify',
                                style: TextStyle(fontSize: 12),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0284C7),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            )
                          else if (_isSampleVerifiedOnly(s))
                            ElevatedButton.icon(
                              onPressed: _isMutatingSample
                                  ? null
                                  : () => _quickAdvanceSampleStage(
                                      s,
                                      'Sample Accepted',
                                    ),
                              icon: const Icon(
                                Icons.check_circle_outline,
                                size: 14,
                              ),
                              label: const Text(
                                'Accept',
                                style: TextStyle(fontSize: 12),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF16A34A),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            )
                          else if (_isSampleVerifiedAndAccepted(s) &&
                              s['status'] != 'Completed' &&
                              s['status'] != 'Pending Verification' &&
                              _isLabPaymentCleared(s))
                            ElevatedButton.icon(
                              onPressed: () => _showResultsEntryDialog(s),
                              icon: const Icon(Icons.edit_note, size: 14),
                              label: const Text(
                                'Enter Lab Results',
                                style: TextStyle(fontSize: 12),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primaryColor,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                          TextButton.icon(
                            onPressed: () => _showUpdateSampleStageDialog(s),
                            icon: const Icon(
                              Icons.track_changes_rounded,
                              size: 15,
                            ),
                            label: const Text('Update Stage'),
                            style: TextButton.styleFrom(
                              foregroundColor: AppTheme.secondaryColor,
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
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sampleMetaPill(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppTheme.textSecondaryColor),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(
              fontSize: 11,
              color: AppTheme.textPrimaryColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSampleInspectorEmptyPrompt() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.qr_code_scanner_rounded,
              size: 36,
              color: AppTheme.primaryColor,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'SPECIMEN INSPECTOR',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: AppTheme.primaryColor,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Scan a Sample Barcode to Inspect',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text(
            'Scan or manually enter an individual sample barcode above to load patient details, verify specimen requirements, and accept or reject the sample.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor),
          ),
        ],
      ),
    );
  }

  Widget _buildSampleInspectorPanel(Map<String, dynamic> s) {
    final stage = _effectiveSampleStage(s);
    final barcode = (s['sample_barcode'] ?? '').toString().trim();
    final hasBarcode = barcode.isNotEmpty;
    final nextStage = _nextRecommendedStage(stage);
    final rawHistory = s['sample_tracking_history'];
    final history = (rawHistory is List ? rawHistory : [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList()
        .reversed
        .toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'SPECIMEN INSPECTOR',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ),
              _buildSampleStatusBadge(stage),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            s['test_name']?.toString() ?? 'Lab Test',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 2),
          Text(
            '${s['patient_name'] ?? 'Patient'} (${s['patient_display_id'] ?? '--'}) • Dr. ${s['doctor_name'] ?? '--'}',
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.textSecondaryColor,
            ),
          ),
          const Divider(height: 16),

          // Patient Details Card
          const Text(
            'PATIENT DETAILS',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: AppTheme.textSecondaryColor,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                if ((s['patient_display_id'] ?? _lastScannedPatient?['patient_id'] ?? '').toString().trim().isNotEmpty)
                  _inspectorKvRow(
                    'Patient ID',
                    (s['patient_display_id'] ?? _lastScannedPatient?['patient_id']).toString(),
                  ),
                if ((s['patient_name'] ?? _lastScannedPatient?['name'] ?? '').toString().trim().isNotEmpty)
                  _inspectorKvRow(
                    'Patient Name',
                    (s['patient_name'] ?? _lastScannedPatient?['name']).toString(),
                  ),
                if ((s['patient_age'] ?? _lastScannedPatient?['age']) != null &&
                    (s['patient_age'] ?? _lastScannedPatient?['age']).toString().trim().isNotEmpty)
                  _inspectorKvRow(
                    'Age',
                    '${s['patient_age'] ?? _lastScannedPatient?['age']} Yrs',
                  ),
                if ((s['patient_gender'] ?? _lastScannedPatient?['gender'] ?? '').toString().trim().isNotEmpty)
                  _inspectorKvRow(
                    'Gender',
                    (s['patient_gender'] ?? _lastScannedPatient?['gender']).toString(),
                  ),
                if ((s['patient_phone'] ?? _lastScannedPatient?['phone'] ?? '').toString().trim().isNotEmpty)
                  _inspectorKvRow(
                    'Mobile Number',
                    (s['patient_phone'] ?? _lastScannedPatient?['phone']).toString(),
                  ),
                if ((s['blood_group'] ?? _lastScannedPatient?['blood_group'] ?? '').toString().trim().isNotEmpty)
                  _inspectorKvRow(
                    'Blood Group',
                    (s['blood_group'] ?? _lastScannedPatient?['blood_group']).toString(),
                  ),
                if ((s['consultation_date'] ?? s['created_at']) != null)
                  _inspectorKvRow(
                    'Consultation Date',
                    _formatDate(s['consultation_date'] ?? s['created_at']),
                  ),
                if ((s['doctor_name'] ?? '').toString().trim().isNotEmpty)
                  _inspectorKvRow(
                    'Consulting Doctor',
                    'Dr. ${s['doctor_name']}',
                  ),
                if ((s['department'] ?? _lastScannedPatient?['department'] ?? '').toString().trim().isNotEmpty)
                  _inspectorKvRow(
                    'Department',
                    (s['department'] ?? _lastScannedPatient?['department']).toString(),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Sample Requirements Card
          const Text(
            'SAMPLE REQUIREMENTS',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: AppTheme.textSecondaryColor,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                if (hasBarcode) _inspectorKvRow('Barcode ID', barcode),
                _inspectorKvRow('Lab Test', (s['test_name'] ?? 'Lab Test').toString()),
                _inspectorKvRow('Status', stage),
                _inspectorKvRow(
                  'Specimen Type',
                  (s['sample_type'] ?? 'Serum').toString(),
                ),
                _inspectorKvRow(
                  'Container / Tube',
                  (s['container_type'] ?? 'Standard').toString(),
                ),
                _inspectorKvRow(
                  'Quantity',
                  (s['sample_quantity'] ?? '1 Container / Tube').toString(),
                ),
                _inspectorKvRow(
                  'Current Location',
                  (s['sample_location'] ?? 'Laboratory').toString(),
                ),
                _inspectorKvRow(
                  'Collected By',
                  (s['collected_by'] ?? '--').toString(),
                ),
                _inspectorKvRow('Collected At', _formatDate(s['collected_at'])),
                if ((s['dispatched_by'] ?? '').toString().trim().isNotEmpty)
                  _inspectorKvRow('Dispatched By', s['dispatched_by'].toString()),
                if (s['dispatched_at'] != null)
                  _inspectorKvRow('Dispatched At', _formatDate(s['dispatched_at'])),
                _inspectorKvRow(
                  'Received in Lab',
                  _formatDate(s['received_in_lab_at']),
                ),
                if (s['lab_sample_verified_at'] != null)
                  _inspectorKvRow(
                    'Verified At',
                    _formatDate(s['lab_sample_verified_at']),
                  ),
                if ((s['sample_rejection_reason'] ?? '').toString().trim().isNotEmpty)
                  _inspectorKvRow(
                    'Rejection Reason',
                    s['sample_rejection_reason'].toString(),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Stage Progression Controls
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (nextStage != null)
                ElevatedButton.icon(
                  onPressed: _isMutatingSample
                      ? null
                      : () => _quickAdvanceSampleStage(s, nextStage),
                  icon: Icon(
                    nextStage == 'Sample Verified'
                        ? Icons.verified_user_outlined
                        : nextStage == 'Sample Accepted'
                        ? Icons.check_circle_outline
                        : Icons.arrow_forward_rounded,
                    size: 16,
                  ),
                  label: Text(
                    nextStage == 'Sample Verified'
                        ? 'Verify Sample'
                        : nextStage == 'Sample Accepted'
                        ? 'Accept Sample'
                        : 'Move to $nextStage',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: nextStage == 'Sample Verified'
                        ? const Color(0xFF0284C7)
                        : const Color(0xFF16A34A),
                    foregroundColor: Colors.white,
                  ),
                ),
              if (_isSampleVerifiedAndAccepted(s) &&
                  s['status'] != 'Completed' &&
                  s['status'] != 'Pending Verification' &&
                  _isLabPaymentCleared(s))
                ElevatedButton.icon(
                  onPressed: () => _showResultsEntryDialog(s),
                  icon: const Icon(Icons.edit_note, size: 17),
                  label: const Text('Enter Lab Results'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                  ),
                ),
              OutlinedButton.icon(
                onPressed: _isMutatingSample
                    ? null
                    : () => _showUpdateSampleStageDialog(s),
                icon: const Icon(Icons.edit_outlined, size: 15),
                label: const Text('Custom Stage / Edit'),
              ),
              if (stage != 'Completed' && stage != 'Rejected')
                TextButton.icon(
                  onPressed: _isMutatingSample
                      ? null
                      : () => _showUpdateSampleStageDialog({
                          ...s,
                          'sample_status': 'Rejected',
                        }),
                  icon: const Icon(
                    Icons.report_problem_outlined,
                    size: 15,
                    color: AppTheme.dangerColor,
                  ),
                  label: const Text(
                    'Reject',
                    style: TextStyle(color: AppTheme.dangerColor),
                  ),
                ),
            ],
          ),

          const Divider(height: 24),
          const Text(
            'CUSTODY TIMELINE',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: AppTheme.textSecondaryColor,
            ),
          ),
          const SizedBox(height: 10),
          if (history.isEmpty)
            const Text(
              'No custody scans recorded yet. Update stage to start tracking.',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondaryColor,
              ),
            )
          else
            Column(
              children: history.map((ev) {
                final rawEvStatus = (ev['status'] ?? 'Updated').toString();
                final evStatus = _normalizeSampleStage(rawEvStatus);
                final evLoc = (ev['location'] ?? '').toString();
                final evActor = (ev['actor'] ?? '').toString();
                final rawEvNotes = (ev['notes'] ?? '').toString();
                final evNotes =
                    rawEvNotes.toLowerCase().contains(
                          'auto-generated unique barcode',
                        ) ||
                        rawEvNotes.toLowerCase().contains('generated barcode')
                    ? ''
                    : rawEvNotes;
                final evTime = _formatDate(ev['timestamp']);
                final dotColor = _sampleStageColor(evStatus);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 4),
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: dotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    evStatus,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                Text(
                                  evTime,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: AppTheme.textSecondaryColor,
                                  ),
                                ),
                              ],
                            ),
                            if (evLoc.isNotEmpty || evActor.isNotEmpty)
                              Text(
                                [
                                  if (evLoc.isNotEmpty) evLoc,
                                  if (evActor.isNotEmpty) evActor,
                                ].join(' • '),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppTheme.textSecondaryColor,
                                ),
                              ),
                            if (evNotes.isNotEmpty)
                              Text(
                                evNotes,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppTheme.textPrimaryColor,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _inspectorKvRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppTheme.textSecondaryColor,
              ),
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
}
