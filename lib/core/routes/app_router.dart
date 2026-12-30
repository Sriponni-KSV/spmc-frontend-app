import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/patient_model.dart';
import '../../models/user_model.dart';
import '../../models/appointment_model.dart';
import '../../providers/auth_provider.dart';
import '../../screens/admin_dashboard.dart';
import '../../screens/dashboard_page.dart'; // Doctor Dashboard
import '../../screens/forgot_password_page.dart';
import '../../screens/login_page.dart';
import '../../screens/force_change_password_screen.dart';
import '../../screens/nurse_dashboard.dart';
import '../../screens/front_desk_dashboard.dart';
import '../../screens/lab_dashboard.dart';
import '../../screens/sample_scan_result_screen.dart';
import '../../screens/pharmacy_dashboard.dart';
import '../../screens/inventory_manager_dashboard.dart';
import '../../screens/ipd_patient_detail_page.dart';
import '../../screens/patient_portal_screen.dart';
import '../../utils/app_theme.dart';
import '../../utils/logout_helper.dart';
import '../../utils/modal_history_observer.dart';
import '../../utils/unsaved_changes_helper.dart';
import '../../widgets/access_denied_widget.dart';
import 'route_constants.dart';
import 'screens/not_found_screen.dart';

class AppRouter {
  static final GlobalKey<NavigatorState> parentNavigatorKey =
      GlobalKey<NavigatorState>();

  static Map<String, dynamic>? _lastKnownDoctorIpdAdmission;
  static Map<String, dynamic>? _lastKnownNurseIpdAdmission;
  static AppointmentModel? _lastKnownDoctorAppointment;

  static void clearLastKnownDoctorAppointment() {
    _lastKnownDoctorAppointment = null;
  }

  static PatientModel? _parsePatient(dynamic extra) {
    if (extra == null) return null;
    if (extra is PatientModel) return extra;
    if (extra is Map) {
      try {
        return PatientModel.fromJson(Map<String, dynamic>.from(extra));
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  static UserModel? _parseUser(dynamic extra) {
    if (extra == null) return null;
    if (extra is UserModel) return extra;
    if (extra is Map) {
      try {
        return UserModel.fromJson(Map<String, dynamic>.from(extra));
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  static AppointmentModel? _parseAppointment(dynamic extra) {
    if (extra == null) return null;
    if (extra is AppointmentModel) return extra;
    if (extra is Map) {
      try {
        return AppointmentModel.fromJson(Map<String, dynamic>.from(extra));
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  static GoRouter? _cachedRouter;

  static GoRouter getRouter(AuthProvider authProvider) {
    if (_cachedRouter != null) return _cachedRouter!;
    ModalHistoryHelper.initialize(parentNavigatorKey);

    _cachedRouter = GoRouter(
      navigatorKey: parentNavigatorKey,
      initialLocation: AppRoutes.login,
      debugLogDiagnostics: true,
      refreshListenable: authProvider,
      observers: [ModalHistoryObserver()],

      // 🛑 ROUTE GUARDS & DYNAMIC REDIRECTION (Auth & Role-Based Checks)
      redirect: (context, state) {
        final isLoggedIn = authProvider.user != null;
        final isScanRoute = state.matchedLocation.startsWith('/scan/');
        final goingToPublic =
            state.matchedLocation == AppRoutes.login ||
            state.matchedLocation == AppRoutes.forgotPassword ||
            state.matchedLocation == AppRoutes.resetPassword ||
            state.matchedLocation == AppRoutes.forceChangePassword;

        // 1. Unauthenticated Users: Redirect to Login (except public & QR scan routes)
        if (!isLoggedIn) {
          UnsavedChangesHelper.clear();
          if (!goingToPublic && !isScanRoute) {
            return AppRoutes.login;
          }
          return null; // Stay on public or scan screen
        }

        // 2. Validate Role — if user's role has been deleted or unassigned, immediately display Access Denied
        final userRole = authProvider.user!.role.trim();
        const validRoles = [
          'Super Admin',
          'Admin',
          'Supervisor',
          'Doctor',
          'Anaesthetist',
          'Nurse',
          'Home Care Nurse',
          'Head Nurse',
          'Front Desk',
          'Receptionist',
          'Reception',
          'Lab',
          'Pharmacy',
          'Pharmacy Admin',
          'Inventory Manager',
          'Patient',
        ];

        if (userRole.isEmpty ||
            !validRoles.contains(userRole) ||
            (!AppRoutes.showPatientPortal && userRole == 'Patient')) {
          if (state.matchedLocation != AppRoutes.accessDenied) {
            return AppRoutes.accessDenied;
          }
          return null;
        }

        // If user now has a valid role and tries to visit access denied screen, send to dashboard
        if (state.matchedLocation == AppRoutes.accessDenied) {
          return AppRoutes.dashboard;
        }

        // Allow authenticated users to open /scan/:barcode directly
        if (isScanRoute) {
          return null;
        }

        // 3. Authenticated Users attempting to access public routes or generic /dashboard: Redirect directly to role dashboard
        if (goingToPublic || state.matchedLocation == AppRoutes.dashboard) {
          final role = authProvider.user!.role;
          if (role == 'Home Care Nurse') {
            return AppRoutes.nurseHomeVisits;
          } else if (role == 'Nurse' || role == 'Head Nurse') {
            return AppRoutes.nurseDashboard;
          } else if (role == 'Admin' ||
              role == 'Supervisor' ||
              role == 'Super Admin') {
            return AppRoutes.adminDashboard;
          } else if (role == 'Front Desk' ||
              role == 'Receptionist' ||
              role == 'Reception') {
            return AppRoutes.receptionDashboard;
          } else if (role == 'Lab') {
            return AppRoutes.labDashboard;
          } else if (role == 'Radiology') {
            return AppRoutes.radiologyDashboard;
          } else if (role == 'Pharmacy' || role == 'Pharmacy Admin') {
            return AppRoutes.pharmacyDashboard;
          } else if (role == 'Inventory Manager') {
            return AppRoutes.inventoryDashboard;
          } else if (role == 'Patient') {
            return AppRoutes.patientDashboard;
          } else if (role == 'Doctor' || role == 'Anaesthetist') {
            return AppRoutes.doctorDashboard;
          } else {
            return AppRoutes.accessDenied;
          }
        }

        // 4. Role-based Route Prefix Guarding
        final path = state.matchedLocation;
        final currentUser = authProvider.user!;

        if (path.startsWith('/admin')) {
          final isAdmin =
              userRole == 'Admin' ||
              userRole == 'Supervisor' ||
              userRole == 'Super Admin';
          if (!isAdmin) {
            return AppRoutes.dashboard; // Redirect to user's home dashboard
          }
          if (path == AppRoutes.adminUsers &&
              !currentUser.hasPermission('manage_users')) {
            return AppRoutes.adminDashboard;
          }
          if (path == AppRoutes.adminPatients &&
              !currentUser.hasPermission('view_patients')) {
            return AppRoutes.adminDashboard;
          }
          if (path == AppRoutes.adminSettings &&
              !currentUser.hasPermission('manage_rbac')) {
            return AppRoutes.adminDashboard;
          }
          if (path == AppRoutes.adminAppointments &&
              !currentUser.hasPermission('book_appointment')) {
            return AppRoutes.adminDashboard;
          }
          if (path == AppRoutes.adminOpd &&
              !currentUser.hasPermission('opd_assistance')) {
            return AppRoutes.adminDashboard;
          }
          if (path == AppRoutes.adminIpd &&
              !currentUser.hasPermission('ipd_doctor_rounds')) {
            return AppRoutes.adminDashboard;
          }
          if (path == AppRoutes.adminOt &&
              !currentUser.hasPermission('ot_surgeries')) {
            return AppRoutes.adminDashboard;
          }
          if (path == AppRoutes.adminShifts &&
              !currentUser.hasPermission('manage_shifts')) {
            return AppRoutes.adminDashboard;
          }
          if (path == AppRoutes.adminBilling &&
              !currentUser.hasPermission('op_billing')) {
            return AppRoutes.adminDashboard;
          }
          if (path == AppRoutes.adminHomeVisits &&
              !currentUser.hasPermission('home_visit_care')) {
            return AppRoutes.adminDashboard;
          }
          if ((path == AppRoutes.adminViewPatient ||
                  path == AppRoutes.adminEditPatient) &&
              state.extra == null) {
            return AppRoutes.adminPatients;
          }
        } else if (path.startsWith('/nurse')) {
          final isNurse = userRole == 'Nurse' ||
              userRole == 'Home Care Nurse' ||
              userRole == 'Head Nurse';
          if (!isNurse) {
            return AppRoutes.dashboard;
          }
          // Home Care Nurse has no Dashboard page — redirect straight to Home Visit Care
          if (userRole == 'Home Care Nurse' && path == AppRoutes.nurseDashboard) {
            return AppRoutes.nurseHomeVisits;
          }
          if ((path == AppRoutes.nursePatients ||
                  path == AppRoutes.nurseViewPatient) &&
              !currentUser.hasPermission('view_patients')) {
            return AppRoutes.nurseDashboard;
          }
          if ((path == AppRoutes.nurseNewPatient ||
                  path == AppRoutes.nurseEditPatient) &&
              !currentUser.hasPermission('add_patient') &&
              !currentUser.hasPermission('edit_patients')) {
            return AppRoutes.nurseDashboard;
          }
          if ((path == AppRoutes.nurseAppointments ||
                  path == AppRoutes.nurseBookAppointment) &&
              !currentUser.hasPermission('book_appointment')) {
            return AppRoutes.nurseDashboard;
          }
          if (path == AppRoutes.nurseOpd &&
              !currentUser.hasPermission('opd_assistance')) {
            return AppRoutes.nurseDashboard;
          }
          if (path == AppRoutes.nurseIpd &&
              !currentUser.hasPermission('ipd_nursing_care') &&
              !currentUser.hasPermission('ipd_admission_counter')) {
            return AppRoutes.nurseDashboard;
          }
          if (path == AppRoutes.nurseOt &&
              !currentUser.hasPermission('ot_nursing_consumables') &&
              !currentUser.hasPermission('ot_who_checklist')) {
            return AppRoutes.nurseDashboard;
          }
          if (path == AppRoutes.nurseHomeVisits &&
              !currentUser.hasPermission('home_visit_care')) {
            return AppRoutes.nurseDashboard;
          }
          if (path == AppRoutes.nurseIpdMonitoring) {
            if (state.extra != null && state.extra is Map) {
              _lastKnownNurseIpdAdmission = Map<String, dynamic>.from(
                state.extra as Map,
              );
            } else if (_lastKnownNurseIpdAdmission == null) {
              return AppRoutes.nurseIpd;
            }
          }
          if ((path == AppRoutes.nurseViewPatient ||
                  path == AppRoutes.nurseEditPatient) &&
              state.extra == null) {
            return AppRoutes.nursePatients;
          }
        } else if (path.startsWith('/doctor')) {
          final isDoctor = userRole == 'Doctor' || userRole == 'Anaesthetist';
          if (!isDoctor) {
            return AppRoutes.dashboard;
          }
          if ((path == AppRoutes.doctorConsultation ||
                  path == AppRoutes.doctorDashboardConsultation) &&
              !currentUser.hasPermission('conduct_consultations') &&
              !isDoctor) {
            return AppRoutes.doctorDashboard;
          }
          if (path == AppRoutes.doctorLabReports &&
              !currentUser.hasPermission('view_lab_reports')) {
            return AppRoutes.doctorDashboard;
          }
          if (path == AppRoutes.doctorPatientRegistry &&
              !currentUser.hasPermission('view_patients')) {
            return AppRoutes.doctorDashboard;
          }
          if (path == AppRoutes.doctorAppointments &&
              !currentUser.hasPermission('book_appointment')) {
            return AppRoutes.doctorDashboard;
          }
          if ((path == AppRoutes.doctorIpd ||
                  path == AppRoutes.doctorIpdMonitoring) &&
              !currentUser.hasPermission('ipd_doctor_rounds') &&
              !isDoctor) {
            return AppRoutes.doctorDashboard;
          }
          if (path == AppRoutes.doctorOt &&
              !currentUser.hasPermission('ot_surgeries') &&
              !currentUser.hasPermission('ot_anaesthesia_pac')) {
            return AppRoutes.doctorDashboard;
          }
          if (path == AppRoutes.doctorDictation) {
            if (!currentUser.hasPermission('ot_surgeries') &&
                !currentUser.hasPermission('ot_anaesthesia_pac')) {
              return AppRoutes.doctorDashboard;
            }
            return AppRoutes.doctorOt;
          }
          if (path == AppRoutes.doctorLabReports &&
              userRole == 'Anaesthetist') {
            return AppRoutes.dashboard;
          }
          if (path == AppRoutes.doctorDashboardConsultation) {
            final appt = _parseAppointment(state.extra);
            if (appt != null) {
              _lastKnownDoctorAppointment = appt;
            } else if (_lastKnownDoctorAppointment == null) {
              return AppRoutes.doctorDashboard;
            }
          }
          if (path == AppRoutes.doctorConsultationsEdit) {
            final appt = _parseAppointment(state.extra);
            if (appt != null) {
              _lastKnownDoctorAppointment = appt;
            } else if (_lastKnownDoctorAppointment == null) {
              return AppRoutes.doctorPatients;
            }
          }
          if (path == AppRoutes.doctorIpdMonitoring) {
            if (state.extra != null && state.extra is Map) {
              _lastKnownDoctorIpdAdmission = Map<String, dynamic>.from(
                state.extra as Map,
              );
            } else if (_lastKnownDoctorIpdAdmission == null) {
              return AppRoutes.doctorIpd;
            }
          }
        } else if (path.startsWith('/reception')) {
          // Allow reception routes or redirect (in case reception features are merged with Nurse)
          final isReception =
              userRole == 'Receptionist' ||
              userRole == 'Reception' ||
              userRole == 'Front Desk' ||
              userRole == 'Nurse' ||
              userRole == 'Head Nurse';
          if (!isReception) {
            return AppRoutes.dashboard;
          }
          if ((path == AppRoutes.frontDeskPatients ||
                  path == AppRoutes.frontDeskViewPatient) &&
              !currentUser.hasPermission('view_patients')) {
            return AppRoutes.receptionDashboard;
          }
          if ((path == AppRoutes.frontDeskAppointments ||
                  path == AppRoutes.frontDeskBookAppointment) &&
              !currentUser.hasPermission('book_appointment')) {
            return AppRoutes.receptionDashboard;
          }
          if (path == AppRoutes.frontDeskAdmissionCounter &&
              !currentUser.hasPermission('ipd_admission_counter')) {
            return AppRoutes.receptionDashboard;
          }
          if (path == AppRoutes.frontDeskBilling &&
              !currentUser.hasPermission('op_billing')) {
            return AppRoutes.receptionDashboard;
          }
          if ((path == AppRoutes.frontDeskViewPatient ||
                  path == AppRoutes.frontDeskEditPatient) &&
              state.extra == null) {
            return AppRoutes.frontDeskPatients;
          }
        } else if (path.startsWith('/lab')) {
          final isLab = userRole == 'Lab';
          if (!isLab) {
            return AppRoutes.dashboard;
          }
        } else if (path.startsWith('/pharmacy')) {
          final isPharmacy =
              userRole == 'Pharmacy' || userRole == 'Pharmacy Admin';
          if (!isPharmacy) {
            return AppRoutes.dashboard;
          }
        } else if (path.startsWith('/inventory-portal')) {
          final isInventoryMgr =
              userRole == 'Inventory Manager' ||
              userRole == 'Admin' ||
              userRole == 'Super Admin';
          if (!isInventoryMgr) {
            return AppRoutes.dashboard;
          }
        } else if (path.startsWith('/patient')) {
          final isPatient =
              AppRoutes.showPatientPortal && userRole == 'Patient';
          if (!isPatient) {
            return AppRoutes.dashboard;
          }
        }

        return null; // Allow access
      },

      // 📡 PUBLIC & PROTECTED ROUTE DEFINITIONS
      routes: [
        // --- Access Denied Screen ---
        GoRoute(
          path: AppRoutes.accessDenied,
          builder: (context, state) => Scaffold(
            appBar: AppBar(
              title: const Text('Access Restricted'),
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
              actions: [
                IconButton(
                  icon: const Icon(Icons.logout),
                  tooltip: 'Logout',
                  onPressed: () => LogoutHelper.logout(context),
                ),
              ],
            ),
            body: AccessDeniedWidget(
              message:
                  'Access Denied: Your assigned role has been deleted or unassigned. You do not have access to any functionality. Please contact your system administrator.',
              onBack: () => LogoutHelper.logout(context),
            ),
          ),
        ),

        // --- Public Routes ---
        GoRoute(
          path: AppRoutes.sampleScanResult,
          pageBuilder: (context, state) => NoTransitionPage(
            key: ValueKey('scan_${state.pathParameters['barcode'] ?? ''}'),
            child: SampleScanResultScreen(
              barcode: state.pathParameters['barcode'] ?? '',
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.login,
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: AppRoutes.forgotPassword,
          builder: (context, state) => const ForgotPasswordScreen(),
        ),
        GoRoute(
          path: AppRoutes.resetPassword,
          builder: (context, state) => const ForgotPasswordScreen(),
        ),
        GoRoute(
          path: AppRoutes.forceChangePassword,
          builder: (context, state) {
            final email = state.uri.queryParameters['email'] ?? '';
            return ForceChangePasswordScreen(email: email);
          },
        ),

        // --- Common Protected Route (redirects to role-specific dashboard) ---
        GoRoute(
          path: AppRoutes.dashboard,
          builder: (context, state) =>
              const SizedBox.shrink(), // Never rendered; always redirected by guard
        ),

        // --- Admin Protected Routes ---
        GoRoute(
          path: AppRoutes.adminDashboard,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 0),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminUsers,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 1),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminViewStaff,
          pageBuilder: (context, state) => NoTransitionPage(
            key: const ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(
              initialIndex: 1,
              viewingStaffProfile: _parseUser(state.extra),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminPatients,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 2),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminNewPatient,
          pageBuilder: (context, state) => NoTransitionPage(
            key: const ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(
              initialIndex: 2,
              isRegisteringPatient: true,
              existingPatient: _parsePatient(state.extra),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminEditPatient,
          pageBuilder: (context, state) => NoTransitionPage(
            key: const ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(
              initialIndex: 2,
              isRegisteringPatient: true,
              existingPatient: _parsePatient(state.extra),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminViewPatient,
          pageBuilder: (context, state) => NoTransitionPage(
            key: const ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(
              initialIndex: 2,
              viewPatient: _parsePatient(state.extra),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminSettings,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 3),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminAppointments,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 4),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminOpd,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 5),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminIpd,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 6),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminOt,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 7),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminShifts,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 8),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminIcu,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 9),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminInventory,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 11),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminBilling,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 10),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminHomeVisits,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 12),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminHomeVisitSummary,
          pageBuilder: (context, state) {
            final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
            return NoTransitionPage(
              key: ValueKey('admin_home_visit_summary_$id'),
              child: AdminDashboardScreen(
                initialIndex: 12,
                selectedHomeVisitId: id,
              ),
            );
          },
        ),
        GoRoute(
          path: AppRoutes.adminMedicationCatalog,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 13),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminHomeVisitConsumables,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 14),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminCarriedKitItems,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 15),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminIpdBeds,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 16),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminBillingServices,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 17),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminLabTestsMaster,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 18),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminSpecializations,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 19),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminDbInitialization,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 20),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminDepartments,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 21),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminOperationTheatres,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 22),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminNurseShifts,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 23),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminRegionalAddress,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 24),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminAttendance,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 25),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminPayroll,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 26),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminMembershipRewards,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 27),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminConsultationQueue,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 28),
          ),
        ),
        GoRoute(
          path: AppRoutes.adminInsurance,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('admin_dashboard'),
            child: AdminDashboardScreen(initialIndex: 29),
          ),
        ),

        // --- Nurse Protected Routes ---
        GoRoute(
          path: AppRoutes.nurseDashboard,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(initialIndex: 0),
          ),
        ),
        GoRoute(
          path: AppRoutes.nursePatients,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(initialIndex: 1),
          ),
        ),
        GoRoute(
          path: AppRoutes.nurseNewPatient,
          pageBuilder: (context, state) => NoTransitionPage(
            key: const ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(
              initialIndex: 1,
              isRegisteringPatient: true,
              existingPatient: _parsePatient(state.extra),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.nurseEditPatient,
          pageBuilder: (context, state) => NoTransitionPage(
            key: const ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(
              initialIndex: 1,
              isRegisteringPatient: true,
              existingPatient: _parsePatient(state.extra),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.nurseViewPatient,
          pageBuilder: (context, state) => NoTransitionPage(
            key: const ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(
              initialIndex: 1,
              viewPatient: _parsePatient(state.extra),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.nurseAppointments,
          pageBuilder: (context, state) => NoTransitionPage(
            key: const ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(
              initialIndex: 2,
              initialAppointmentDate: state.uri.queryParameters['date'],
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.nurseBookAppointment,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(initialIndex: 2, forceBooking: true),
          ),
        ),
        GoRoute(
          path: AppRoutes.nurseDocAppointments,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(initialIndex: 8),
          ),
        ),
        GoRoute(
          path: AppRoutes.nurseDoctors,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(initialIndex: 3),
          ),
        ),
        GoRoute(
          path: AppRoutes.nurseProfile,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(initialIndex: 4),
          ),
        ),
        GoRoute(
          path: AppRoutes.nurseProfileEdit,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(
              initialIndex: 4,
              isEditingProfile: true,
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.nurseAttendance,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(initialIndex: 10),
          ),
        ),
        GoRoute(
          path: AppRoutes.nurseOpd,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(initialIndex: 5),
          ),
        ),
        GoRoute(
          path: AppRoutes.nurseConsultationQueue,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(initialIndex: 12),
          ),
        ),
        GoRoute(
          path: AppRoutes.nurseIpd,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(initialIndex: 6),
          ),
        ),
        GoRoute(
          path: AppRoutes.nurseIpdMonitoring,
          pageBuilder: (context, state) {
            Map<String, dynamic> adm = {};
            if (state.extra != null && state.extra is Map) {
              adm = Map<String, dynamic>.from(state.extra as Map);
              _lastKnownNurseIpdAdmission = adm;
            } else if (_lastKnownNurseIpdAdmission != null) {
              adm = _lastKnownNurseIpdAdmission!;
            }
            return NoTransitionPage(
              key: const ValueKey('nurse_ipd_monitoring'),
              child: IPDPatientDetailPage(admission: adm),
            );
          },
        ),
        GoRoute(
          path: AppRoutes.nurseOt,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(initialIndex: 7),
          ),
        ),
        GoRoute(
          path: AppRoutes.nurseSampleTracking,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(initialIndex: 11),
          ),
        ),
        GoRoute(
          path: AppRoutes.nurseInsurance,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(initialIndex: 13),
          ),
        ),
        GoRoute(
          path: AppRoutes.nurseHomeVisits,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(initialIndex: 9),
          ),
        ),
        GoRoute(
          path: '/nurse/home-visits/execute',
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(initialIndex: 9),
          ),
        ),
        GoRoute(
          path: AppRoutes.nurseHomeVisitExecute,
          pageBuilder: (context, state) {
            final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
            return NoTransitionPage(
              key: const ValueKey('nurse_dashboard'),
              child: NurseDashboardScreen(
                initialIndex: 9,
                selectedHomeVisitId: id > 0 ? id : null,
                isReadOnlyHomeVisit: false,
              ),
            );
          },
        ),
        GoRoute(
          path: '/nurse/home-visits/summary',
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('nurse_dashboard'),
            child: NurseDashboardScreen(initialIndex: 9),
          ),
        ),
        GoRoute(
          path: AppRoutes.nurseHomeVisitSummary,
          pageBuilder: (context, state) {
            final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
            return NoTransitionPage(
              key: const ValueKey('nurse_dashboard'),
              child: NurseDashboardScreen(
                initialIndex: 9,
                selectedHomeVisitId: id > 0 ? id : null,
                isReadOnlyHomeVisit: true,
              ),
            );
          },
        ),

        // --- Lab Protected Routes ---
        GoRoute(
          path: AppRoutes.labDashboard,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('lab_dashboard'),
            child: LabDashboardScreen(initialIndex: 0),
          ),
        ),
        GoRoute(
          path: AppRoutes.radiologyDashboard,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('radiology_dashboard'),
            child: LabDashboardScreen(initialIndex: 0, departmentMode: 'Radiology'),
          ),
        ),
        GoRoute(
          path: AppRoutes.labPending,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('lab_dashboard'),
            child: LabDashboardScreen(initialIndex: 1),
          ),
        ),
        GoRoute(
          path: AppRoutes.labCompleted,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('lab_dashboard'),
            child: LabDashboardScreen(initialIndex: 2),
          ),
        ),
        GoRoute(
          path: AppRoutes.labProfile,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('lab_dashboard'),
            child: LabDashboardScreen(initialIndex: 3),
          ),
        ),
        GoRoute(
          path: AppRoutes.labResources,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('lab_dashboard'),
            child: LabDashboardScreen(initialIndex: 4),
          ),
        ),
        GoRoute(
          path: AppRoutes.labBilling,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('lab_dashboard'),
            child: LabDashboardScreen(initialIndex: 5),
          ),
        ),
        GoRoute(
          path: AppRoutes.labSampleTracking,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('lab_dashboard'),
            child: LabDashboardScreen(initialIndex: 6),
          ),
        ),
        GoRoute(
          path: AppRoutes.labAttendance,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('lab_dashboard'),
            child: LabDashboardScreen(initialIndex: 7),
          ),
        ),

        // --- Pharmacy Protected Routes ---
        GoRoute(
          path: AppRoutes.pharmacyDashboard,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('pharmacy_dashboard'),
            child: PharmacyDashboardScreen(initialIndex: 0),
          ),
        ),
        GoRoute(
          path: AppRoutes.pharmacyInventory,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('pharmacy_dashboard'),
            child: PharmacyDashboardScreen(initialIndex: 1),
          ),
        ),
        GoRoute(
          path: AppRoutes.pharmacyProfile,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('pharmacy_dashboard'),
            child: PharmacyDashboardScreen(initialIndex: 2),
          ),
        ),
        GoRoute(
          path: AppRoutes.pharmacyBilling,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('pharmacy_dashboard'),
            child: PharmacyDashboardScreen(initialIndex: 3),
          ),
        ),
        GoRoute(
          path: AppRoutes.pharmacyAttendance,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('pharmacy_dashboard'),
            child: PharmacyDashboardScreen(initialIndex: 4),
          ),
        ),
        GoRoute(
          path: AppRoutes.pharmacyLoyalty,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('pharmacy_dashboard'),
            child: PharmacyDashboardScreen(initialIndex: 5),
          ),
        ),

        // --- Inventory Manager Protected Routes ---
        GoRoute(
          path: AppRoutes.inventoryDashboard,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('inventory_manager_dashboard'),
            child: InventoryManagerDashboardScreen(initialIndex: 0),
          ),
        ),
        GoRoute(
          path: AppRoutes.inventoryProfile,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('inventory_manager_dashboard'),
            child: InventoryManagerDashboardScreen(initialIndex: 1),
          ),
        ),
        GoRoute(
          path: AppRoutes.inventoryAttendance,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('inventory_manager_dashboard'),
            child: InventoryManagerDashboardScreen(initialIndex: 2),
          ),
        ),

        // --- Doctor Protected Routes ---
        GoRoute(
          path: AppRoutes.doctorDashboard,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('doctor_dashboard'),
            child: DashboardScreen(initialIndex: 0),
          ),
        ),
        GoRoute(
          path: AppRoutes.doctorDashboardConsultation,
          pageBuilder: (context, state) => NoTransitionPage(
            key: const ValueKey('doctor_dashboard_consultation'),
            child: DashboardScreen(
              initialIndex: 0,
              activeAppointment:
                  _parseAppointment(state.extra) ?? _lastKnownDoctorAppointment,
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.doctorConsultationsEdit,
          pageBuilder: (context, state) => NoTransitionPage(
            key: const ValueKey('doctor_consultations_edit'),
            child: DashboardScreen(
              initialIndex: 1,
              activeAppointment:
                  _parseAppointment(state.extra) ?? _lastKnownDoctorAppointment,
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.doctorPatients,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('doctor_dashboard'),
            child: DashboardScreen(initialIndex: 1),
          ),
        ),
        GoRoute(
          path: AppRoutes.doctorConsultation,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('doctor_dashboard'),
            child: DashboardScreen(initialIndex: 1),
          ),
        ),
        GoRoute(
          path: AppRoutes.doctorIpd,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('doctor_dashboard'),
            child: DashboardScreen(initialIndex: 3),
          ),
        ),
        GoRoute(
          path: AppRoutes.doctorIpdMonitoring,
          pageBuilder: (context, state) {
            Map<String, dynamic> adm = {};
            if (state.extra != null && state.extra is Map) {
              adm = Map<String, dynamic>.from(state.extra as Map);
              _lastKnownDoctorIpdAdmission = adm;
            } else if (_lastKnownDoctorIpdAdmission != null) {
              adm = _lastKnownDoctorIpdAdmission!;
            }
            return NoTransitionPage(
              key: const ValueKey('doctor_ipd_monitoring'),
              child: IPDPatientDetailPage(admission: adm),
            );
          },
        ),
        GoRoute(
          path: AppRoutes.doctorOt,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('doctor_dashboard'),
            child: DashboardScreen(initialIndex: 4),
          ),
        ),
        GoRoute(
          path: AppRoutes.doctorDictation,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('doctor_dashboard'),
            child: DashboardScreen(initialIndex: 4),
          ),
        ),
        GoRoute(
          path: AppRoutes.doctorLabReports,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('doctor_dashboard'),
            child: DashboardScreen(initialIndex: 6),
          ),
        ),
        GoRoute(
          path: AppRoutes.doctorPatientRegistry,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('doctor_patients'),
            child: DashboardScreen(initialIndex: 7),
          ),
        ),
        GoRoute(
          path: AppRoutes.doctorAppointments,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('doctor_appointments'),
            child: DashboardScreen(initialIndex: 8),
          ),
        ),
        GoRoute(
          path: AppRoutes.doctorProfile,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('doctor_dashboard'),
            child: DashboardScreen(initialIndex: 2),
          ),
        ),
        GoRoute(
          path: AppRoutes.doctorProfileEdit,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('doctor_dashboard'),
            child: DashboardScreen(initialIndex: 2, isEditingProfile: true),
          ),
        ),
        GoRoute(
          path: AppRoutes.doctorAttendance,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('doctor_dashboard'),
            child: DashboardScreen(initialIndex: 9),
          ),
        ),
        GoRoute(
          path: AppRoutes.doctorConsultationQueue,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('doctor_dashboard'),
            child: DashboardScreen(initialIndex: 10),
          ),
        ),
        GoRoute(
          path: AppRoutes.doctorInsurance,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('doctor_dashboard'),
            child: DashboardScreen(initialIndex: 11),
          ),
        ),

        // --- Reception Protected Routes ---
        GoRoute(
          path: AppRoutes.receptionDashboard,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('reception_dashboard'),
            child: FrontDeskDashboardScreen(initialIndex: 0),
          ),
        ),
        GoRoute(
          path: AppRoutes.receptionAppointments,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('reception_dashboard'),
            child: FrontDeskDashboardScreen(initialIndex: 2),
          ),
        ),
        GoRoute(
          path: AppRoutes.frontDeskPatients,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('reception_dashboard'),
            child: FrontDeskDashboardScreen(initialIndex: 1),
          ),
        ),
        GoRoute(
          path: AppRoutes.frontDeskNewPatient,
          pageBuilder: (context, state) => NoTransitionPage(
            key: const ValueKey('reception_dashboard'),
            child: FrontDeskDashboardScreen(
              initialIndex: 1,
              isRegisteringPatient: true,
              existingPatient: _parsePatient(state.extra),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.frontDeskEditPatient,
          pageBuilder: (context, state) => NoTransitionPage(
            key: const ValueKey('reception_dashboard'),
            child: FrontDeskDashboardScreen(
              initialIndex: 1,
              isRegisteringPatient: true,
              existingPatient: _parsePatient(state.extra),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.frontDeskViewPatient,
          pageBuilder: (context, state) => NoTransitionPage(
            key: const ValueKey('reception_dashboard'),
            child: FrontDeskDashboardScreen(
              initialIndex: 1,
              viewPatient: _parsePatient(state.extra),
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.frontDeskBookAppointment,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('reception_dashboard'),
            child: FrontDeskDashboardScreen(
              initialIndex: 2,
              forceBooking: true,
            ),
          ),
        ),

        GoRoute(
          path: AppRoutes.frontDeskDoctors,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('reception_dashboard'),
            child: FrontDeskDashboardScreen(initialIndex: 3),
          ),
        ),
        GoRoute(
          path: AppRoutes.frontDeskAdmissionCounter,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('reception_dashboard'),
            child: FrontDeskDashboardScreen(initialIndex: 4),
          ),
        ),
        GoRoute(
          path: AppRoutes.frontDeskBilling,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('reception_dashboard'),
            child: FrontDeskDashboardScreen(initialIndex: 6),
          ),
        ),
        GoRoute(
          path: AppRoutes.frontDeskProfile,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('reception_dashboard'),
            child: FrontDeskDashboardScreen(initialIndex: 5),
          ),
        ),
        GoRoute(
          path: AppRoutes.frontDeskProfileEdit,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('reception_dashboard'),
            child: FrontDeskDashboardScreen(
              initialIndex: 5,
              isEditingProfile: true,
            ),
          ),
        ),
        GoRoute(
          path: AppRoutes.frontDeskAttendance,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('reception_dashboard'),
            child: FrontDeskDashboardScreen(initialIndex: 7),
          ),
        ),
        GoRoute(
          path: AppRoutes.frontDeskConsultationQueue,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('reception_dashboard'),
            child: FrontDeskDashboardScreen(initialIndex: 8),
          ),
        ),
        GoRoute(
          path: AppRoutes.frontDeskInsurance,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('reception_dashboard'),
            child: FrontDeskDashboardScreen(initialIndex: 9),
          ),
        ),

        // --- Patient Portal Protected Routes ---
        GoRoute(
          path: AppRoutes.patientDashboard,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('patient_portal'),
            child: PatientPortalScreen(initialIndex: 0),
          ),
        ),
        GoRoute(
          path: AppRoutes.patientAppointments,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('patient_portal'),
            child: PatientPortalScreen(initialIndex: 1),
          ),
        ),
        GoRoute(
          path: AppRoutes.patientPrescriptions,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('patient_portal'),
            child: PatientPortalScreen(initialIndex: 2),
          ),
        ),
        GoRoute(
          path: AppRoutes.patientReports,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('patient_portal'),
            child: PatientPortalScreen(initialIndex: 3),
          ),
        ),
        GoRoute(
          path: AppRoutes.patientProfile,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('patient_portal'),
            child: PatientPortalScreen(initialIndex: 4),
          ),
        ),
        GoRoute(
          path: AppRoutes.patientWallet,
          pageBuilder: (context, state) => const NoTransitionPage(
            key: ValueKey('patient_portal'),
            child: PatientPortalScreen(initialIndex: 6),
          ),
        ),
      ],

      // 🔍 404 UNKNOWN ROUTE HANDLING
      errorBuilder: (context, state) => const NotFoundScreen(),
    );
    return _cachedRouter!;
  }

  static GoRouter createRouter(BuildContext context) {
    if (_cachedRouter != null) return _cachedRouter!;
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    return getRouter(authProvider);
  }
}
