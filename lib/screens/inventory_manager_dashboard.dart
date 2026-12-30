import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../core/routes/route_constants.dart';
import '../utils/app_theme.dart';
import '../providers/auth_provider.dart';
import '../widgets/nurse_widgets.dart' show LiveClock;
import '../utils/logout_helper.dart';
import '../utils/sidebar_state.dart';
import '../widgets/user_profile_dialog.dart';
import 'inventory_management_view.dart';
import '../widgets/access_denied_widget.dart';
import '../utils/app_localizations.dart';
import '../widgets/app_top_bar_actions.dart';
import '../widgets/notifications_dialog.dart';
import 'my_attendance_view.dart';

class InventoryManagerDashboardScreen extends StatefulWidget {
  final int initialIndex;
  const InventoryManagerDashboardScreen({super.key, this.initialIndex = 0});

  @override
  State<InventoryManagerDashboardScreen> createState() =>
      _InventoryManagerDashboardScreenState();
}

class _InventoryManagerDashboardScreenState
    extends State<InventoryManagerDashboardScreen> {
  int _selectedIndex = 0;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final List<int> _tabHistory = [];
  bool _isRestoringHistory = false;
  bool _isNavigatingBack = false;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
  }

  @override
  void didUpdateWidget(covariant InventoryManagerDashboardScreen oldWidget) {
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
      });
    }
  }

  void _changePage(int index) {
    if (!mounted) return;
    switch (index) {
      case 0:
        context.go(AppRoutes.inventoryDashboard);
        break;
      case 1:
        context.go(AppRoutes.inventoryProfile);
        break;
      case 2:
        context.go(AppRoutes.inventoryAttendance);
        break;
      default:
        context.go(AppRoutes.inventoryDashboard);
    }
  }

  void _handleBack() {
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
        _handleBack();
      },
      child: Scaffold(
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
                child: Column(
                  children: [
                    _buildHeader(context, isMobile),
                    Expanded(child: _buildMainContent(isMobile)),
                  ],
                ),
              ),
            ],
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
                borderRadius:
                    isMobile ? BorderRadius.zero : BorderRadius.circular(20),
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
                  builder: (context, sidebarBox) {
                    final showCollapsed = effectiveCollapsed ||
                        (!isMobile && sidebarBox.maxWidth < 210);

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
                                color: AppTheme.getBorderColor(context)
                                    .withValues(alpha: 0.6),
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
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                              : Row(
                                  children: [
                                    Image.asset(
                                      'assets/image/sriPonniLogo.png',
                                      width: 36,
                                      height: 36,
                                      fit: BoxFit.contain,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'Sri Ponni',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                              color:
                                                  AppTheme.getTextPrimaryColor(
                                                context,
                                              ),
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          Text(
                                            'Inventory Portal',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: AppTheme
                                                  .getTextSecondaryColor(
                                                context,
                                              ),
                                              fontWeight: FontWeight.w600,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (!isMobile)
                                      IconButton(
                                        onPressed: () =>
                                            SidebarState.setCollapsed(true),
                                        tooltip: 'Collapse Sidebar',
                                        icon: const Icon(
                                          Icons.chevron_left_rounded,
                                          color: AppTheme.primaryColor,
                                        ),
                                      ),
                                  ],
                                ),
                        ),
                        Expanded(
                          child: ListView(
                            padding: EdgeInsets.symmetric(
                              vertical: 14,
                              horizontal: showCollapsed ? 8 : 12,
                            ),
                            children: [
                              _buildSidebarItem(
                                0,
                                Icons.inventory_2_outlined,
                                context.tr(
                                  'inventory',
                                  fallback: 'Inventory Management',
                                ),
                                isMobile: isMobile,
                                isCollapsed: showCollapsed,
                              ),
                              _buildSidebarItem(
                                2,
                                Icons.access_time_outlined,
                                'My Attendance',
                                isMobile: isMobile,
                                isCollapsed: showCollapsed,
                              ),
                              _buildSidebarItem(
                                1,
                                Icons.person_outline,
                                context.tr('profile', fallback: 'My Profile'),
                                isMobile: isMobile,
                                isCollapsed: showCollapsed,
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
                                  color: AppTheme.getBorderColor(context)
                                      .withValues(alpha: 0.6),
                                ),
                              ),
                            ),
                            child: Center(
                              child: IconButton(
                                onPressed: () =>
                                    SidebarState.setCollapsed(false),
                                tooltip: 'Expand Sidebar',
                                icon: const Icon(
                                  Icons.chevron_right_rounded,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                            ),
                          ),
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
                                      children: [
                                        InkWell(
                                          onTap: () => UserProfileDialog.show(
                                            context,
                                            user,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(18),
                                          child: CircleAvatar(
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
                                        ),
                                        const SizedBox(height: 8),
                                        IconButton(
                                          icon: Icon(
                                            Icons.logout,
                                            size: 18,
                                            color:
                                                AppTheme.getTextSecondaryColor(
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
                                    )
                                  : Row(
                                      children: [
                                        Expanded(
                                          child: InkWell(
                                            onTap: () => UserProfileDialog.show(
                                              context,
                                              user,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(8),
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
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        user.fullname,
                                                        style: TextStyle(
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          fontSize: 13,
                                                          color: AppTheme
                                                              .getTextPrimaryColor(
                                                            context,
                                                          ),
                                                        ),
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                      Text(
                                                        context.translateRole(
                                                          user.role,
                                                        ),
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          color: AppTheme
                                                              .getTextSecondaryColor(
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
                                            color:
                                                AppTheme.getTextSecondaryColor(
                                              context,
                                            ),
                                          ),
                                          tooltip: 'Logout',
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
    String title, {
    required bool isMobile,
    required bool isCollapsed,
  }) {
    final bool isSelected = _selectedIndex == index;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: isSelected ? AppTheme.primaryColor : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            if (isMobile) Navigator.of(context).pop();
            _changePage(index);
          },
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: isCollapsed ? 0 : 14,
              vertical: 12,
            ),
            child: isCollapsed
                ? Tooltip(
                    message: title,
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
                            color: isSelected
                                ? Colors.white
                                : AppTheme.getTextPrimaryColor(context),
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.w500,
                            fontSize: 13.5,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isMobile) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        isMobile ? 16 : 24,
        16,
        isMobile ? 16 : 24,
        8,
      ),
      child: Row(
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
                'SPMC Inventory Management Portal',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryColor,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          const SizedBox(width: 12),
          const NotificationBellButton(
            subtitle: 'Replenishment requests, low stock & expiry alerts',
          ),
          const SizedBox(width: 8),
          AppTopBarActions(
            showClock: !isMobile,
            liveClockWidget: const LiveClock(isDark: false),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContent(bool isMobile) {
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    final canViewInventory = user != null &&
        (user.role == 'Inventory Manager' ||
            user.role == 'Admin' ||
            user.role == 'Super Admin' ||
            user.hasPermission('manage_inventory_stock') ||
            user.hasPermission('pharmacy_inventory'));

    switch (_selectedIndex) {
      case 0:
        if (canViewInventory) {
          return InventoryManagementView(isMobile: isMobile);
        }
        return const AccessDeniedWidget();
      case 1:
        return _buildProfileView(isMobile);
      case 2:
        return MyAttendanceView(isMobile: isMobile);
      default:
        return InventoryManagementView(isMobile: isMobile);
    }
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
          if (user != null)
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: AppTheme.getBorderColor(context)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.fullname,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Role: ${context.translateRole(user.role)}',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppTheme.getTextSecondaryColor(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Email: ${user.email}',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppTheme.getTextSecondaryColor(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
