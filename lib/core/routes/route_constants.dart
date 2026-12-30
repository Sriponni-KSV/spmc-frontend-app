class AppRoutes {
  // Public Routes
  static const String login = '/login';
  static const String forgotPassword = '/forgot-password';
  static const String resetPassword = '/reset-password';
  static const String forceChangePassword = '/force-change-password';

  // Common Protected Routes
  static const String dashboard = '/dashboard';
  static const String accessDenied = '/access-denied';

  // Admin Routes
  static const String adminDashboard = '/admin/dashboard';
  static const String adminUsers = '/admin/staff-management';
  static const String adminViewStaff = '/admin/staff-management/view';
  static const String adminPatients = '/admin/patients';
  static const String adminNewPatient = '/admin/patients/new-patient';
  static const String adminEditPatient = '/admin/patients/edit';
  static const String adminViewPatient = '/admin/patients/view';
  static const String adminSettings = '/admin/access-control';
  static const String adminAppointments = '/admin/appointments';
  static const String adminOpd = '/admin/opd-management';
  static const String adminIpd = '/admin/ipd-management';
  static const String adminOt = '/admin/ot-management';
  static const String adminShifts = '/admin/shift-allocation';
  static const String adminIcu = '/admin/icu-emergency';
  static const String adminPharmacy = '/admin/pharmacy';
  static const String adminInventory = '/admin/inventory-management';
  static const String adminBilling = '/admin/billing';
  static const String adminHomeVisits = '/admin/home-visits';
  static const String adminHomeVisitSummary = '/admin/home-visits/summary/:id';
  static const String adminMedicationCatalog = '/admin/medication-catalog';
  static const String adminHomeVisitConsumables =
      '/admin/home-visit-consumables';
  static const String adminCarriedKitItems = '/admin/carried-kit-items';
  static const String adminIpdBeds = '/admin/ipd-beds';
  static const String adminBillingServices = '/admin/billing-services';
  static const String adminLabTestsMaster = '/admin/lab-tests-master';
  static const String adminSpecializations = '/admin/specializations-master';
  static const String adminDbInitialization = '/admin/db-initialization';
  static const String adminDepartments = '/admin/departments';
  static const String adminOperationTheatres = '/admin/operation-theatres';
  static const String adminNurseShifts = '/admin/nurse-shifts';
  static const String adminRegionalAddress = '/admin/regional-address';
  static const String adminAttendance = '/admin/attendance';
  static const String adminPayroll = '/admin/payroll';
  static const String adminInsurance = '/admin/insurance';
  static const String adminMembershipRewards = '/admin/membership-rewards';
  static const String adminConsultationQueue = '/admin/consultation-queue';

  // Nurse Routes
  static const String nurseDashboard = '/nurse/dashboard';
  static const String nursePatients = '/nurse/patients';
  static const String nurseNewPatient = '/nurse/patients/new-patient';
  static const String nurseEditPatient = '/nurse/patients/edit';
  static const String nurseViewPatient = '/nurse/patients/view';
  static const String nurseAppointments = '/nurse/appointments';
  static const String nurseBookAppointment = '/nurse/appointments/book';
  static const String nurseDocAppointments = '/nurse/doc-appointments';
  static const String nurseDoctors = '/nurse/doctors';
  static const String nurseProfile = '/nurse/profile';
  static const String nurseProfileEdit = '/nurse/profile/edit';
  static const String nurseOpd = '/nurse/opd-assistance';
  static const String nurseIpd = '/nurse/ipd-management';
  static const String nurseIpdMonitoring =
      '/nurse/ipd-management/nursing-station';
  static const String nurseOt = '/nurse/ot-management';
  static const String nurseSampleTracking = '/nurse/lab-sample-barcodes';
  static const String nurseHomeVisits = '/nurse/home-visits';
  static const String nurseConsultationQueue = '/nurse/consultation-queue';
  static const String nurseAttendance = '/nurse/my-attendance';
  static const String nurseInsurance = '/nurse/insurance';
  static const String nurseHomeVisitExecute = '/nurse/home-visits/execute/:id';
  static const String nurseHomeVisitSummary = '/nurse/home-visits/summary/:id';

  // Doctor Routes
  static const String doctorDashboard = '/doctor/dashboard';
  static const String doctorDashboardConsultation =
      '/doctor/dashboard/consultation';
  static const String doctorPatients = '/doctor/consultations';
  static const String doctorConsultation = '/doctor/consultations';
  static const String doctorConsultationSession =
      '/doctor/consultations/session';
  static const String doctorConsultationsEdit = '/doctor/consultations/edit';
  static const String doctorIpd = '/doctor/ipd-management';
  static const String doctorIpdMonitoring = '/doctor/ipd-management/monitoring';
  static const String doctorProfile = '/doctor/profile';
  static const String doctorProfileEdit = '/doctor/profile/edit';
  static const String doctorOt = '/doctor/ot-management';
  static const String doctorDictation = '/doctor/ai-dictation';
  static const String doctorLabReports = '/doctor/lab-reports';
  static const String doctorPatientRegistry = '/doctor/patient-registry';
  static const String doctorAppointments = '/doctor/appointments';
  static const String doctorAttendance = '/doctor/my-attendance';
  static const String doctorInsurance = '/doctor/insurance';
  static const String doctorConsultationQueue = '/doctor/consultation-queue';

  // Reception & Front Desk Routes
  static const String receptionDashboard = '/reception/dashboard';
  static const String receptionAppointments = '/reception/appointments';
  static const String frontDeskPatients = '/reception/patients';
  static const String frontDeskNewPatient = '/reception/patients/new-patient';
  static const String frontDeskEditPatient = '/reception/patients/edit';
  static const String frontDeskViewPatient = '/reception/patients/view';
  static const String frontDeskBookAppointment = '/reception/appointments/book';
  static const String frontDeskAppointments = '/reception/appointments';
  static const String frontDeskDoctors = '/reception/doctors';
  static const String frontDeskAdmissionCounter =
      '/reception/admission-counter';
  static const String frontDeskBilling = '/reception/billing';
  static const String frontDeskProfile = '/reception/profile';
  static const String frontDeskProfileEdit = '/reception/profile/edit';
  static const String frontDeskAttendance = '/reception/my-attendance';
  static const String frontDeskInsurance = '/reception/insurance';
  static const String frontDeskConsultationQueue =
      '/reception/consultation-queue';

  // Lab Routes
  static const String labDashboard = '/lab/dashboard';
  static const String radiologyDashboard = '/radiology/dashboard';
  static const String labPending = '/lab/pending-tests';
  static const String labCompleted = '/lab/completed-tests';
  static const String labProfile = '/lab/profile';
  static const String labResources = '/lab/resources';
  static const String labBilling = '/lab/billing';
  static const String labAttendance = '/lab/my-attendance';
  static const String labSampleTracking = '/lab/sample-tracking';
  static const String sampleScanResult = '/scan/:barcode';

  // Pharmacy Routes
  static const String pharmacyDashboard = '/pharmacy/dashboard';
  static const String pharmacyInventory = '/pharmacy/inventory';
  static const String pharmacyProfile = '/pharmacy/profile';
  static const String pharmacyBilling = '/pharmacy/billing';
  static const String pharmacyAttendance = '/pharmacy/my-attendance';
  static const String pharmacyLoyalty = '/pharmacy/loyalty';

  // Inventory Manager Portal Routes
  static const String inventoryDashboard = '/inventory-portal/dashboard';
  static const String inventoryProfile = '/inventory-portal/profile';
  static const String inventoryAttendance = '/inventory-portal/my-attendance';

  // Patient Portal Feature Flag & Routes
  static bool get showPatientPortal => true;
  static const String patientDashboard = '/patient/dashboard';
  static const String patientAppointments = '/patient/appointments';
  static const String patientPrescriptions = '/patient/prescriptions';
  static const String patientReports = '/patient/reports';
  static const String patientProfile = '/patient/profile';
  static const String patientWallet = '/patient/wallet';
}
