import 'package:flutter/material.dart';
import '../models/user_model.dart';

/// Navigation item definition for Nurse Dashboard.
class NurseNavItem {
  final int index;
  final IconData icon;
  final String label;
  final String? permissionRequired;
  final bool isVisible;

  const NurseNavItem({
    required this.index,
    required this.icon,
    required this.label,
    this.permissionRequired,
    this.isVisible = true,
  });
}

/// Centralized Navigation Configuration for Nurse Dashboard.
///
/// To show or hide any menu item, simply change the boolean flags below
/// to `true` (visible) or `false` (hidden).
class NurseNavConfig {
  // =========================================================================
  // MENU VISIBILITY TOGGLES
  // =========================================================================

  /// Dashboard Overview (Visible)
  static const bool showDashboard = true;

  /// Insurance & TPA Management (Hidden for now)
  static const bool showInsuranceTpa = false;

  /// Patients Directory (Visible)
  static const bool showPatients = true;

  /// Home Visit Care & Services (Visible)
  static const bool showHomeVisitCare = true;

  /// Smart Consultation Queue (Visible)
  static const bool showConsultationQueue = true;

  /// Appointments (Visible)
  static const bool showAppointments = true;

  /// Doctors Directory (Visible)
  static const bool showDoctors = true;

  /// OPD Assistance (Visible)
  static const bool showOpdAssistance = true;

  /// IPD Management (Visible)
  static const bool showIpdManagement = true;

  /// OT Management (Visible)
  static const bool showOtManagement = true;

  /// Lab Test Barcodes & Sample Collection (Visible)
  static const bool showLabSampleBarcodes = true;

  /// Profile Screen (Visible)
  static const bool showProfile = true;

  // =========================================================================
  // HELPER METHOD TO FILTER AND RETURN ACTIVE MENU ITEMS
  // =========================================================================
  static List<NurseNavItem> getVisibleNavItems(UserModel? user) {
    final List<NurseNavItem> allItems = [
      const NurseNavItem(
        index: 0,
        icon: Icons.dashboard_outlined,
        label: 'Dashboard',
        isVisible: showDashboard,
      ),
      const NurseNavItem(
        index: 9,
        icon: Icons.home_work_outlined,
        label: 'Home Visit Care',
        permissionRequired: 'home_visit_care',
        isVisible: showHomeVisitCare,
      ),
      const NurseNavItem(
        index: 1,
        icon: Icons.people_outline,
        label: 'Patients',
        permissionRequired: 'view_patients',
        isVisible: showPatients,
      ),
      const NurseNavItem(
        index: 2,
        icon: Icons.calendar_today_outlined,
        label: 'Appointments',
        permissionRequired: 'book_appointment',
        isVisible: showAppointments,
      ),
      const NurseNavItem(
        index: 3,
        icon: Icons.medical_services_outlined,
        label: 'Doctors',
        permissionRequired: 'view_patients',
        isVisible: showDoctors,
      ),
      const NurseNavItem(
        index: 5,
        icon: Icons.local_hospital_outlined,
        label: 'OPD Assistance',
        permissionRequired: 'opd_assistance',
        isVisible: showOpdAssistance,
      ),
      const NurseNavItem(
        index: 12,
        icon: Icons.queue_play_next_outlined,
        label: 'Consultation Queue',
        permissionRequired: 'opd_assistance',
        isVisible: showConsultationQueue,
      ),
      const NurseNavItem(
        index: 6,
        icon: Icons.bedroom_child_outlined,
        label: 'IPD Management',
        permissionRequired: 'ipd_nursing_care',
        isVisible: showIpdManagement,
      ),
      const NurseNavItem(
        index: 7,
        icon: Icons.healing_outlined,
        label: 'OT Management',
        permissionRequired: 'ot_nursing_consumables',
        isVisible: showOtManagement,
      ),
      const NurseNavItem(
        index: 11,
        icon: Icons.qr_code_scanner_outlined,
        label: 'Lab Samples',
        isVisible: showLabSampleBarcodes,
      ),
      const NurseNavItem(
        index: 12,
        icon: Icons.verified_user_outlined,
        label: 'Insurance & TPA',
        isVisible: showInsuranceTpa,
      ),
      const NurseNavItem(
        index: 4,
        icon: Icons.person_outline,
        label: 'Profile',
        isVisible: showProfile,
      ),
    ];

    return allItems.where((item) {
      if (!item.isVisible) return false;
      // Hide Dashboard & hospital-only tabs for Home Care Nurse — they land directly on Home Visit Care
      if (user?.role == 'Home Care Nurse') {
        return item.index == 9 || item.index == 1 || item.index == 4;
      }
      if (user?.role == 'Super Admin') return true;
      if (item.permissionRequired != null) {
        if (item.permissionRequired == 'ot_nursing_consumables') {
          return (user?.hasPermission('ot_nursing_consumables') ?? false) ||
                 (user?.hasPermission('ot_who_checklist') ?? false);
        }
        if (item.permissionRequired == 'ipd_nursing_care') {
          return (user?.hasPermission('ipd_nursing_care') ?? false) ||
                 (user?.hasPermission('ipd_admission_counter') ?? false);
        }
        return user?.hasPermission(item.permissionRequired!) ?? false;
      }
      return true;
    }).toList();
  }

  /// Returns the initial tab index after login for the given nurse user.
  static int getInitialTabIndex(UserModel? user) {
    if (user?.role == 'Home Care Nurse') return 9; // Home Visit Care
    return 0; // Dashboard
  }
}
