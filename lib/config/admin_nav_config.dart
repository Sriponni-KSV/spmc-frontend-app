import 'package:flutter/material.dart';
import '../models/user_model.dart';

// Test commit

/// Navigation item definition for Admin Dashboard.
class AdminNavItem {
  final int index;
  final IconData icon;
  final String label;
  final String? requiredRole;
  final String? permissionRequired;
  final bool isVisible;

  const AdminNavItem({
    required this.index,
    required this.icon,
    required this.label,
    this.requiredRole,
    this.permissionRequired,
    this.isVisible = true,
  });
}

/// Catalog Sub-Item definition for Master Catalog
class AdminCatalogSubItem {
  final int index;
  final IconData icon;
  final String label;
  final bool isVisible;

  const AdminCatalogSubItem({
    required this.index,
    required this.icon,
    required this.label,
    this.isVisible = true,
  });
}

/// Structured navigation entry supporting either a direct screen or an expandable module with submenus.
class AdminNavEntry {
  final int? index;
  final String? groupKey;
  final IconData icon;
  final String label;
  final List<AdminNavEntry> children;

  const AdminNavEntry({
    this.index,
    this.groupKey,
    required this.icon,
    required this.label,
    this.children = const [],
  });

  bool get isGroup => children.isNotEmpty && groupKey != null;

  bool containsIndex(int selectedIndex) {
    if (index == selectedIndex) return true;
    return children.any((child) => child.index == selectedIndex);
  }
}

/// Logical category section in the Admin navigation drawer/sidebar.
class AdminNavSection {
  final String title;
  final List<AdminNavEntry> entries;

  const AdminNavSection({required this.title, required this.entries});
}

/// Centralized Navigation Configuration for Admin Dashboard.
///
/// To show or hide any section/menu in the Admin Dashboard, simply toggle its boolean flag
/// below (`true` to show, `false` to hide).
class AdminNavConfig {
  // =========================================================================
  // MAIN MENU VISIBILITY TOGGLES
  // =========================================================================

  /// Dashboard Overview (Visible)
  static const bool showDashboard = true;

  /// Staff Management (Visible)
  static const bool showStaffManagement = true;

  /// Patients Directory (Visible)
  static const bool showPatients = true;

  /// Home Visit Care & Services (Visible)
  static const bool showHomeVisitCare = true;

  /// Master Catalog Parent Menu (Visible)
  static const bool showMasterCatalog = true;

  // -------------------------------------------------------------------------
  // Hidden Menus (Change to `true` whenever you want to display them)
  // -------------------------------------------------------------------------

  /// Access Control / RBAC (Visible)
  static const bool showAccessControl = true;

  /// Appointments (Visible)
  static const bool showAppointments = true;

  /// OPD Management (Visible)
  static const bool showOpdManagement = true;

  /// Smart Consultation Queue (Visible)
  static const bool showConsultationQueue = true;

  /// IPD Management (Visible)
  static const bool showIpdManagement = true;

  /// OT Management (Visible)
  static const bool showOtManagement = true;

  /// Shift Allocation (Visible)
  static const bool showShiftAllocation = true;

  /// Attendance Management (Visible)
  static const bool showAttendanceManagement = true;

  /// Payroll Management (Visible)
  static const bool showPayrollManagement = true;

  /// Insurance & TPA Management (Hidden for now)
  static const bool showInsuranceTpa = false;

  /// ICU & Emergency (Visible)
  static const bool showIcuEmergency = false;

  /// Billing & Invoices (Visible)
  static const bool showBillingInvoices = true;

  // =========================================================================
  // CATALOG SUB-ITEM VISIBILITY TOGGLES
  // =========================================================================
  static const bool showFoodStockManagement = true;
  static const bool showInventoryManagement = showFoodStockManagement;
  static const bool showMedicineCatalog = true;
  static const bool showHomeVisitConsumables = true;
  static const bool showCarriedKitItems = true;
  static const bool showIpdBeds = true;
  static const bool showBillingServices = true;
  static const bool showLabTestsMaster = true;
  static const bool showSpecializationsMaster = false;
  static const bool showDbInitialization = false;
  static const bool showDepartments = true;
  static const bool showOperationTheatres = true;
  static const bool showNurseShifts = true;
  static const bool showRegionalAddress = true;

  // =========================================================================
  // HELPER METHODS TO FILTER AND RETURN ACTIVE MENU ITEMS
  // =========================================================================

  /// Returns the list of visible top-level navigation items
  static List<AdminNavItem> getVisibleNavItems(UserModel? user) {
    final List<AdminNavItem> allItems = [
      const AdminNavItem(
        index: 0,
        icon: Icons.admin_panel_settings_outlined,
        label: 'Dashboard',
        isVisible: showDashboard,
      ),
      const AdminNavItem(
        index: 1,
        icon: Icons.people_outline,
        label: 'Staff Management',
        permissionRequired: 'manage_users',
        isVisible: showStaffManagement,
      ),
      const AdminNavItem(
        index: 2,
        icon: Icons.sick_outlined,
        label: 'Patients',
        permissionRequired: 'view_patients',
        isVisible: showPatients,
      ),
      const AdminNavItem(
        index: 3,
        icon: Icons.security_outlined,
        label: 'Access Control (RBAC)',
        permissionRequired: 'manage_rbac',
        isVisible: showAccessControl,
      ),
      const AdminNavItem(
        index: 4,
        icon: Icons.calendar_month_outlined,
        label: 'Appointments',
        permissionRequired: 'book_appointment',
        isVisible: showAppointments,
      ),
      const AdminNavItem(
        index: 5,
        icon: Icons.monitor_heart_outlined,
        label: 'OPD Management',
        permissionRequired: 'opd_assistance',
        isVisible: showOpdManagement,
      ),
      const AdminNavItem(
        index: 28,
        icon: Icons.queue_play_next_outlined,
        label: 'Consultation Queue',
        permissionRequired: 'opd_assistance',
        isVisible: showConsultationQueue,
      ),
      const AdminNavItem(
        index: 6,
        icon: Icons.hotel_outlined,
        label: 'IPD Management',
        permissionRequired: 'ipd_doctor_rounds',
        isVisible: showIpdManagement,
      ),
      const AdminNavItem(
        index: 7,
        icon: Icons.healing_outlined,
        label: 'OT Management',
        permissionRequired: 'ot_surgeries',
        isVisible: showOtManagement,
      ),
      const AdminNavItem(
        index: 8,
        icon: Icons.schedule_outlined,
        label: 'Shift Allocation',
        permissionRequired: 'manage_shifts',
        isVisible: showShiftAllocation,
      ),
      const AdminNavItem(
        index: 9,
        icon: Icons.emergency_outlined,
        label: 'ICU & Emergency',
        isVisible: showIcuEmergency,
      ),
      const AdminNavItem(
        index: 10,
        icon: Icons.receipt_long_outlined,
        label: 'Billing & Invoices',
        permissionRequired: 'op_billing',
        isVisible: showBillingInvoices,
      ),
      const AdminNavItem(
        index: 27,
        icon: Icons.verified_user_outlined,
        label: 'Insurance & TPA',
        isVisible: showInsuranceTpa,
      ),
      const AdminNavItem(
        index: 12,
        icon: Icons.home_work_outlined,
        label: 'Home Visit Care',
        permissionRequired: 'home_visit_care',
        isVisible: showHomeVisitCare,
      ),
    ];

    final bool isSuperAdmin = user?.role == 'Super Admin';

    return allItems.where((item) {
      if (!item.isVisible) return false;
      if (item.requiredRole != null && user?.role != item.requiredRole) {
        return false;
      }
      if (isSuperAdmin) return true;
      if (item.permissionRequired != null) {
        if (item.permissionRequired == 'opd_assistance') {
          return (user?.hasPermission('opd_assistance') ?? false) ||
              (user?.hasPermission('conduct_consultations') ?? false);
        }
        if (item.permissionRequired == 'ipd_doctor_rounds') {
          return (user?.hasPermission('ipd_doctor_rounds') ?? false) ||
              (user?.hasPermission('ipd_nursing_care') ?? false) ||
              (user?.hasPermission('ipd_admission_counter') ?? false);
        }
        if (item.permissionRequired == 'ot_surgeries') {
          return (user?.hasPermission('ot_surgeries') ?? false) ||
              (user?.hasPermission('ot_anaesthesia_pac') ?? false) ||
              (user?.hasPermission('ot_who_checklist') ?? false) ||
              (user?.hasPermission('ot_nursing_consumables') ?? false);
        }
        if (item.permissionRequired == 'op_billing') {
          return (user?.hasPermission('op_billing') ?? false) ||
              (user?.hasPermission('ipd_billing_settlement') ?? false);
        }
        return user?.hasPermission(item.permissionRequired!) ?? false;
      }
      return true;
    }).toList();
  }

  /// Returns the list of visible catalog sub-items
  static List<AdminCatalogSubItem> getVisibleCatalogSubItems() {
    final List<AdminCatalogSubItem> subItems = [
      const AdminCatalogSubItem(
        index: 11,
        icon: Icons.restaurant_menu_outlined,
        label: 'Food Stock Management',
        isVisible: showFoodStockManagement,
      ),
      const AdminCatalogSubItem(
        index: 13,
        icon: Icons.medication_outlined,
        label: 'Medicine Catalog',
        isVisible: showMedicineCatalog,
      ),
      const AdminCatalogSubItem(
        index: 14,
        icon: Icons.home_repair_service_outlined,
        label: 'Home Visit Consumables',
        isVisible: showHomeVisitConsumables,
      ),
      const AdminCatalogSubItem(
        index: 15,
        icon: Icons.inventory_outlined,
        label: 'Carried Kit Items',
        isVisible: showCarriedKitItems,
      ),
      const AdminCatalogSubItem(
        index: 16,
        icon: Icons.hotel_outlined,
        label: 'IPD Beds',
        isVisible: showIpdBeds,
      ),
      const AdminCatalogSubItem(
        index: 17,
        icon: Icons.payments_outlined,
        label: 'Billing & Services',
        isVisible: showBillingServices,
      ),
      const AdminCatalogSubItem(
        index: 18,
        icon: Icons.biotech_outlined,
        label: 'Lab Tests Catalog',
        isVisible: showLabTestsMaster,
      ),
      const AdminCatalogSubItem(
        index: 19,
        icon: Icons.medical_services_outlined,
        label: 'Specializations Master',
        isVisible: showSpecializationsMaster,
      ),
      const AdminCatalogSubItem(
        index: 20,
        icon: Icons.storage_outlined,
        label: 'Database Initialization',
        isVisible: showDbInitialization,
      ),
      const AdminCatalogSubItem(
        index: 21,
        icon: Icons.apartment_rounded,
        label: 'Department Master',
        isVisible: showDepartments,
      ),
      const AdminCatalogSubItem(
        index: 22,
        icon: Icons.meeting_room_rounded,
        label: 'Operation Theatres Master',
        isVisible: showOperationTheatres,
      ),
      const AdminCatalogSubItem(
        index: 23,
        icon: Icons.schedule_rounded,
        label: 'Nurse Shift Master',
        isVisible: showNurseShifts,
      ),
      const AdminCatalogSubItem(
        index: 24,
        icon: Icons.map_rounded,
        label: 'Regional Address Master',
        isVisible: showRegionalAddress,
      ),
    ];

    return subItems.where((item) => item.isVisible).toList();
  }

  /// Returns organized category sections with submenus nested under their respective modules.
  static List<AdminNavSection> getCategorizedSections(UserModel? user) {
    final bool isSuperAdmin = user?.role == 'Super Admin';
    bool hasPerm(String perm) =>
        isSuperAdmin || (user?.hasPermission(perm) ?? false);

    final bool canOpd =
        hasPerm('opd_assistance') || hasPerm('conduct_consultations');
    final bool canIpd =
        hasPerm('ipd_doctor_rounds') ||
        hasPerm('ipd_nursing_care') ||
        hasPerm('ipd_admission_counter');
    final bool canOt =
        hasPerm('ot_surgeries') ||
        hasPerm('ot_anaesthesia_pac') ||
        hasPerm('ot_who_checklist') ||
        hasPerm('ot_nursing_consumables');
    final bool canBilling =
        hasPerm('op_billing') || hasPerm('ipd_billing_settlement');
    final bool canCatalogs = showMasterCatalog && hasPerm('manage_catalogs');

    final List<AdminNavSection> sections = [];

    // 1. Dashboard
    if (showDashboard) {
      sections.add(
        const AdminNavSection(
          title: 'DASHBOARD',
          entries: [
            AdminNavEntry(
              index: 0,
              icon: Icons.dashboard_outlined,
              label: 'Dashboard',
            ),
          ],
        ),
      );
    }

    // 2. Patients
    final List<AdminNavEntry> patientEntries = [
      if (showPatients && hasPerm('view_patients'))
        const AdminNavEntry(
          index: 2,
          icon: Icons.groups_outlined,
          label: 'Patients',
        ),
      if (showAppointments && hasPerm('book_appointment'))
        const AdminNavEntry(
          index: 4,
          icon: Icons.calendar_month_outlined,
          label: 'Appointments',
        ),
      if (showOpdManagement && canOpd)
        const AdminNavEntry(
          index: 5,
          icon: Icons.medical_services_outlined,
          label: 'OPD Management',
        ),
      if (showConsultationQueue && canOpd)
        const AdminNavEntry(
          index: 28,
          icon: Icons.queue_play_next_outlined,
          label: 'Consultation Queue',
        ),
      if (showHomeVisitCare && hasPerm('home_visit_care'))
        const AdminNavEntry(
          index: 12,
          icon: Icons.home_work_outlined,
          label: 'Home Visit Care',
        ),
    ];
    if (patientEntries.isNotEmpty) {
      sections.add(AdminNavSection(title: 'PATIENTS', entries: patientEntries));
    }

    // 3. IPD Management & OT Management
    final List<AdminNavEntry> ipdSubItems = [
      if (showIpdManagement && canIpd)
        const AdminNavEntry(
          index: 6,
          icon: Icons.bedroom_parent_outlined,
          label: 'IPD Admissions & Wards',
        ),
      if (canCatalogs && showIpdBeds)
        const AdminNavEntry(
          index: 16,
          icon: Icons.king_bed_outlined,
          label: 'IPD Beds Master',
        ),
      if (showIcuEmergency)
        const AdminNavEntry(
          index: 9,
          icon: Icons.emergency_outlined,
          label: 'ICU & Emergency',
        ),
    ];

    final List<AdminNavEntry> otSubItems = [
      if (showOtManagement && canOt)
        const AdminNavEntry(
          index: 7,
          icon: Icons.healing_outlined,
          label: 'OT Surgeries & Schedule',
        ),
      if (canCatalogs && showOperationTheatres)
        const AdminNavEntry(
          index: 22,
          icon: Icons.meeting_room_rounded,
          label: 'Operation Theatres',
        ),
    ];

    final List<AdminNavEntry> clinicalOpsEntries = [];
    if (ipdSubItems.length > 1) {
      clinicalOpsEntries.add(
        AdminNavEntry(
          groupKey: 'ipd',
          icon: Icons.hotel_outlined,
          label: 'IPD Management',
          children: ipdSubItems,
        ),
      );
    } else if (ipdSubItems.length == 1) {
      clinicalOpsEntries.add(
        AdminNavEntry(
          index: ipdSubItems.first.index,
          icon: Icons.hotel_outlined,
          label: 'IPD Management',
        ),
      );
    }

    if (otSubItems.length > 1) {
      clinicalOpsEntries.add(
        AdminNavEntry(
          groupKey: 'ot',
          icon: Icons.healing_outlined,
          label: 'OT Management',
          children: otSubItems,
        ),
      );
    } else if (otSubItems.length == 1) {
      clinicalOpsEntries.add(
        AdminNavEntry(
          index: otSubItems.first.index,
          icon: Icons.healing_outlined,
          label: 'OT Management',
        ),
      );
    }

    if (clinicalOpsEntries.isNotEmpty) {
      sections.add(
        AdminNavSection(title: 'CLINICAL MODULES', entries: clinicalOpsEntries),
      );
    }

    // 4. Staff Management
    final List<AdminNavEntry> staffSubItems = [
      if (showStaffManagement && hasPerm('manage_users'))
        const AdminNavEntry(
          index: 1,
          icon: Icons.people_outline,
          label: 'Staff Directory',
        ),
      if (showShiftAllocation && hasPerm('manage_shifts'))
        const AdminNavEntry(
          index: 8,
          icon: Icons.schedule_outlined,
          label: 'Shift Allocation',
        ),
      if (canCatalogs && showNurseShifts)
        const AdminNavEntry(
          index: 23,
          icon: Icons.access_time_rounded,
          label: 'Nurse Shift Master',
        ),
      if (showAttendanceManagement &&
          (user?.role == 'Admin' || user?.role == 'Super Admin'))
        const AdminNavEntry(
          index: 25,
          icon: Icons.fact_check_outlined,
          label: 'Attendance Management',
        ),
      if (showPayrollManagement &&
          (user?.role == 'Admin' || user?.role == 'Super Admin'))
        const AdminNavEntry(
          index: 26,
          icon: Icons.payments_outlined,
          label: 'Payroll Management',
        ),
    ];
    if (staffSubItems.isNotEmpty) {
      sections.add(
        AdminNavSection(
          title: 'STAFF MANAGEMENT',
          entries: staffSubItems.length > 1
              ? [
                  AdminNavEntry(
                    groupKey: 'staff',
                    icon: Icons.badge_outlined,
                    label: 'Staff Management',
                    children: staffSubItems,
                  ),
                ]
              : staffSubItems,
        ),
      );
    }

    // 5. Admin & Catalogs
    final List<AdminNavEntry> catalogChildren = canCatalogs
        ? [
            if (showFoodStockManagement)
              const AdminNavEntry(
                index: 11,
                icon: Icons.restaurant_menu_outlined,
                label: 'Food Stock Management',
              ),
            if (showMedicineCatalog)
              const AdminNavEntry(
                index: 13,
                icon: Icons.medication_outlined,
                label: 'Medicine Catalog',
              ),
            if (showHomeVisitConsumables)
              const AdminNavEntry(
                index: 14,
                icon: Icons.home_repair_service_outlined,
                label: 'Home Visit Consumables',
              ),
            if (showCarriedKitItems)
              const AdminNavEntry(
                index: 15,
                icon: Icons.inventory_2_outlined,
                label: 'Carried Kit Items',
              ),
            if (showBillingServices)
              const AdminNavEntry(
                index: 17,
                icon: Icons.payments_outlined,
                label: 'Billing & Services',
              ),
            if (showLabTestsMaster)
              const AdminNavEntry(
                index: 18,
                icon: Icons.biotech_outlined,
                label: 'Lab Tests Catalog',
              ),
            if (showSpecializationsMaster)
              const AdminNavEntry(
                index: 19,
                icon: Icons.medical_services_outlined,
                label: 'Specializations Master',
              ),
            if (showDbInitialization)
              const AdminNavEntry(
                index: 20,
                icon: Icons.storage_outlined,
                label: 'Database Initialization',
              ),
            if (showRegionalAddress)
              const AdminNavEntry(
                index: 24,
                icon: Icons.map_rounded,
                label: 'Regional Address Master',
              ),
          ]
        : [];

    final List<AdminNavEntry> adminEntries = [
      if (showAccessControl && hasPerm('manage_rbac'))
        const AdminNavEntry(
          index: 3,
          icon: Icons.security_outlined,
          label: 'Access Control (RBAC)',
        ),
      if (showBillingInvoices && canBilling)
        const AdminNavEntry(
          index: 10,
          icon: Icons.receipt_long_outlined,
          label: 'Billing & Invoices',
        ),
      if (showInsuranceTpa &&
          (isSuperAdmin ||
              user?.role == 'Admin' ||
              user?.role == 'Supervisor'))
        const AdminNavEntry(
          index: 27,
          icon: Icons.verified_user_outlined,
          label: 'Insurance & TPA',
        ),
      if (canCatalogs && showDepartments)
        const AdminNavEntry(
          index: 21,
          icon: Icons.apartment_rounded,
          label: 'Department Master',
        ),
      if (user?.role == 'Admin' || isSuperAdmin)
        const AdminNavEntry(
          index: 27,
          icon: Icons.card_giftcard_rounded,
          label: 'Membership & Rewards',
        ),
      if (catalogChildren.isNotEmpty)
        AdminNavEntry(
          groupKey: 'catalog',
          icon: Icons.menu_book_outlined,
          label: 'Master Catalog',
          children: catalogChildren,
        ),
    ];

    if (adminEntries.isNotEmpty) {
      sections.add(AdminNavSection(title: 'ADMIN', entries: adminEntries));
    }

    return sections;
  }
}

// Dummy commit
