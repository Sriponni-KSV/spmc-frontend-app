import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class AppLocalizations {
  final Locale locale;

  AppLocalizations(this.locale);

  static AppLocalizations of(BuildContext context) {
    if (!context.mounted) {
      return AppLocalizations(const Locale('en'));
    }
    try {
      return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
          AppLocalizations(const Locale('en'));
    } catch (_) {
      return AppLocalizations(const Locale('en'));
    }
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static final Map<String, Map<String, String>> _localizedValues = {
    'en': {
      // Navigation
      'dashboard': 'Dashboard',
      'patients': 'Patients',
      'appointments': 'Appointments',
      'doctors': 'Doctors',
      'admission_counter': 'Admission Counter',
      'billing': 'Billing & Invoices',
      'pharmacy': 'Pharmacy',
      'laboratory': 'Laboratory',
      'opd_management': 'OPD Management',
      'ipd_management': 'IPD Management',
      'icu_management': 'ICU Management',
      'ot_management': 'OT Management',
      'inventory': 'Inventory',
      'pending_tests': 'Pending Tests',
      'completed_tests': 'Completed Tests',
      'resources': 'Resources',
      'prescriptions': 'Prescriptions',
      'medicines': 'Medicines',
      'dispense': 'Dispense',
      'reports': 'Reports',
      'staff': 'Staff Management',
      'settings': 'Settings',
      'profile': 'Profile',
      'logout': 'Logout',
      'access_control': 'Access Control (RBAC)',
      'shift_allocation': 'Shift Allocation',
      'icu_emergency': 'ICU & Emergency',
      'master_catalog': 'Master Catalog',
      'medicine_catalog': 'Medicine Catalog',
      'medication_catalog_title': 'Medication Catalog',
      'medication_catalog_desc': 'Manage the master list of medications used across the system',
      'search_by_medicine_name': 'Search by medicine name',
      'add_medication': 'Add Medication',
      'add_new_medication': 'Add New Medication',
      'med_category': 'Category',
      'med_default_unit': 'Default Unit',
      'med_initial_stock': 'Initial Stock Quantity',
      'med_low_stock_alert': 'Low Stock Alert',
      'med_controlled_substance': 'Controlled Substance',
      'med_controlled_desc': 'Requires special prescription & dispensing log',
      'med_total': 'Total',
      'med_in_stock': 'In Stock',
      'med_out_of_stock': 'Out of Stock',
      'med_surgical_item': 'Surgical Item',
      'med_icu_consumable': 'ICU Consumable',
      'med_unit': 'Unit',
      'med_stock_avail': 'Stock Availability',
      'med_actions': 'Actions',
      'med_remove_title': 'Remove Medication',
      'med_remove_confirm': 'Are you sure you want to remove',
      'med_remove_suffix': 'from the medication catalog? This cannot be undone.',
      'med_no_match': 'No medications match',
      'med_empty': 'No medications in catalog yet',
      'med_click_add': 'Click "Add Medication" to add a new entry',
      'home_visit_consumables': 'Home Visit Consumables',
      'carried_kit_items': 'Carried Kit Items',
      'ipd_beds': 'IPD Beds',
      'ipd_bed_catalog': 'IPD Bed Catalog',
      'manage_ipd_beds_subtitle': 'Manage ward beds, live occupancy, sanitization and availability',
      'add_bed': 'Add Bed',
      'add_new_bed': 'Add New IPD Bed',
      'edit_bed': 'Edit Bed',
      'delete_bed': 'Delete Bed',
      'welcome_back': 'Welcome back,',
      'system_admin': 'System Admin',
      'hospital_overview_sub': "Here's what's happening in your hospital today.",
      'total_staff': 'Total Staff',
      'active_home_visits': 'Active Home Visits',
      'active_scheduled': 'Active / Scheduled',
      'view_details': 'View details',
      'admin_actions': 'Administrative Actions',
      'register_new_staff': 'Register\nNew Staff',
      'register_new_patient': 'Register\nNew Patient',
      'system_alerts': 'System Alerts',
      'staff_roster': 'Staff On-Duty Roster',
      'staff_roster_sub': 'Daily scheduled hospital duty presence (Mon – Sun)',
      'today_on_duty': 'Today: {count} On Duty',
      'under_maintenance': 'Under Maintenance',
      'cleaning_sanitizing': 'Cleaning / Sanitizing',
      'ready_for_admission': 'Available (Ready for admission)',
      'bed_number': 'Bed Number',
      'ward_category': 'Ward Category',
      'occupant': 'Occupant',
      'no_beds_found': 'No beds found matching your filters',

      // Actions & General Buttons
      'save': 'Save',
      'cancel': 'Cancel',
      'close': 'Close',
      'submit': 'Submit',
      'edit': 'Edit',
      'delete': 'Delete',
      'search': 'Search',
      'search_anything': 'Search anything...',
      'filter': 'Filter',
      'refresh': 'Refresh',
      'book_appointment': 'Book Appointment',
      'new_patient': 'New Patient',
      'new_patient_registration': 'New Patient Registration',
      'register_patient': 'Register Patient',
      'help': 'Help',
      'share': 'Share',
      'back': 'Back',
      'notifications': 'Notifications',
      'view': 'View',
      'actions': 'Actions',
      'print': 'Print',
      'download': 'Download',
      'export': 'Export',
      'clear': 'Clear',
      'apply': 'Apply',
      'reset': 'Reset',
      'confirm': 'Confirm',
      'proceed': 'Proceed',
      'select': 'Select',
      'loading': 'Loading...',
      'no_data': 'No data available',
      'all': 'All',
      'date': 'Date',
      'time': 'Time',
      'notes': 'Notes',

      // Theme & Settings
      'app_settings': 'Application Settings',
      'language': 'Language',
      'select_language': 'Select Language',
      'english': 'English',
      'tamil': 'தமிழ் (Tamil)',
      'theme': 'Theme Mode',
      'light_mode': 'Light',
      'dark_mode': 'Dark',
      'system_default': 'System Default',
      'language_subtitle': 'Choose your preferred interface language',
      'theme_subtitle': 'Adjust appearance according to your preference',
      'theme_mode_applied': 'Theme updated successfully',
      'language_applied': 'Language updated successfully',

      // Information & Roles
      'status': 'Status',
      'active': 'Active',
      'inactive': 'Inactive',
      'today': 'Today',
      'welcome': 'Welcome',
      'total_patients': 'Total Patients',
      'upcoming_appointments': 'Upcoming Appointments',
      'recent_patients': 'Recent Patients',
      'staff_id': 'Staff Unique ID',
      'email_address': 'Email Address',
      'mobile_number': 'Mobile Number',
      'onboarded_date': 'Onboarded Date',
      'role': 'Role',
      'admin': 'Administrator',
      'super_admin': 'Super Administrator',
      'doctor': 'Doctor',
      'nurse': 'Nurse',
      'front_desk': 'Front Desk',
      'lab_technician': 'Lab Technician',
      'pharmacist': 'Pharmacist',
      'anaesthetist': 'Anaesthetist',
      'confirm_logout': 'Confirm Logout',
      'are_you_sure_logout': 'Are you sure you want to logout?',
      'yes': 'Yes',

      // Login Screen
      'sign_in_dashboard': 'Sign in to access your dashboard',
      'enter_email_address': 'Enter Email Address',
      'password': 'Password',
      'enter_password': 'Enter Password',
      'forgot_password': 'Forgot Password?',
      'sign_in': 'Sign In',
      'please_enter_email': 'Please enter Email Address',
      'valid_email': 'Please enter a valid email address',
      'please_enter_password': 'Please enter Password',
      'password_min_length': 'Password must be at least 8 characters long',
      'hospital_title': 'Sri Ponni\nMedical Dashboard',
      'hospital_subtitle':
          'Secure access for authorized clinical and administrative personnel.',

      // Patient Management
      'patient_records': 'Patients',
      'manage_patient_records': 'Manage patient records and information',
      'search_patients_hint': 'Search patients by name, ID, or phone...',
      'uhid': 'UHID',
      'patient_name': 'Patient Name',
      'age_gender': 'Age / Gender',
      'last_visit': 'Last Visit',
      'all_ages': 'All Ages',
      'all_genders': 'All Genders',
      'all_status': 'All Status',
      'male': 'Male',
      'female': 'Female',
      'other': 'Other',
      'age_range': 'Age Range',
      'date_range': 'Date Range',
      'under_18': 'Under 18',
      '18-35': '18-35',
      '36-60': '36-60',
      'over_60': 'Over 60',
      'any_time': 'Any Time',
      'last_7_days': 'Last 7 Days',
      'last_30_days': 'Last 30 Days',
      'this_year': 'This Year',
      'no_patients_found': 'No patients found',

      // Appointments
      'appointment_management': 'Appointments',
      'manage_appointments_subtitle': 'Track and manage doctor consultations',
      'upcoming': 'Upcoming',
      'completed': 'Completed',
      'cancelled': 'Cancelled',
      'search_appointments_hint': 'Search by patient, doctor, UHID...',
      'date_time': 'Date & Time',
      'slot': 'Slot',
      'select_doctor': 'Select Doctor',
      'select_patient': 'Select Patient',
      'select_date': 'Select Date',
      'no_appointments_found': 'No appointments found',
      'reschedule': 'Reschedule',
      'department': 'Department',
      'type': 'Type',
      'reason': 'Reason',
      'search_appointments':
          'Search appointments by patient, doctor, or department...',

      // Doctors
      'doctor_directory': 'Doctors',
      'doctor_directory_subtitle':
          'View and manage hospital physicians and specialists',
      'search_doctors_hint': 'Search doctor by name, ID, or specialization...',
      'all_doctors': 'All Doctors',
      'available_today': 'Available Today',
      'on_leave': 'On Leave',
      'specialization': 'Specialization',
      'experience': 'Experience',
      'consultation_fee': 'Consultation Fee',

      // Billing & Invoices
      'billing_invoices': 'Billing & Invoices',
      'manage_billing_subtitle':
          'Manage patient billing, invoices, and service catalog',
      'quick_billing': 'Quick Billing',
      'invoices': 'Invoices',
      'generate_invoice': 'Generate Invoice',
      'invoice_no': 'Invoice #',
      'amount': 'Amount',
      'payment_method': 'Payment Method',
      'paid': 'Paid',
      'pending': 'Pending',
      'cash': 'Cash',
      'card': 'Card',
      'upi': 'UPI / Online',
      'subtotal': 'Subtotal',
      'tax': 'Tax',
      'discount': 'Discount',
      'grand_total': 'Grand Total',
      'print_receipt': 'Print Receipt',

      // Pharmacy & Medicines
      'pharmacy_management': 'Pharmacy Management',
      'manage_pharmacy_subtitle':
          'Prescriptions, medicine inventory, and dispensing',
      'dispense_medicine': 'Dispense Medicine',
      'medicine_name': 'Medicine Name',
      'dosage': 'Dosage',
      'quantity': 'Quantity',
      'in_stock': 'In Stock',
      'out_of_stock': 'Out of Stock',
      'low_stock': 'Low Stock',

      // Clinical Queues (OPD / IPD / ICU / OT)
      'outpatient_queue': 'OPD Queue',
      'inpatient_queue': 'IPD Patients',
      'bed_number': 'Bed Number',
      'ward': 'Ward',
      'vitals': 'Vitals',
      'blood_pressure': 'Blood Pressure',
      'pulse': 'Pulse',
      'temperature': 'Temperature',
      'spo2': 'SpO2',
      'height': 'Height',
      'weight': 'Weight',
      'admit_patient': 'Admit Patient',
      'discharge': 'Discharge',

      // Dashboards & Stat Cards
      'active_patients': 'Active Patients',
      'today_revenue': "Today's Revenue",
      'active_doctors': 'Active Doctors',
      'quick_actions': 'Quick Actions',
      'recent_activity': 'Recent Activity',
      'system_overview': 'System Overview',
      'pending_vitals': 'Pending Vitals',
      'critical_alerts': 'Critical Alerts',
      'hello': 'Hello',
      'welcome_hospital_overview':
          "Welcome back! Here's your hospital overview",
      'active_shift': 'Active Shift',
      'active_shift_ipd_notice': 'Active Shift schedules and ward allocations are applicable only for IPD (Inpatient Department).',
      'alert_active_shift_assigned_ipd': 'Active Shift: Assigned to ward (Applicable only for IPD)',
      'alert_no_active_shift_ipd': 'Active Shift: No active shift assignment today (Applicable only for IPD)',
      'general_ward': 'General Ward',
      'assigned_nurse': 'Assigned Nurse',
      'not_assigned': 'Not Assigned',
      'status_assigned': 'Assigned',
      'prev_nurse': 'Prev Nurse',
      'next_nurse': 'Next Nurse',
      'ward_room': 'Ward/Room',
      'none': 'None',
      'view_all': 'View All',
      'view_all_alerts': 'View All Alerts',
      'no_appointments_today': 'No appointments for today',
      'registered': 'Registered',
      'quick': 'Quick',
      'standard': 'Standard',
      'today_appointments': "Today's Appointments",
      'active_admissions': 'Active Admissions',
      'patient_visits': 'Patient Visits',
      'on_duty_doctors': 'On-Duty Doctors',
      'today_home_visits': "Today's Home Visits",
      'hospital_doctor_view': 'Hospital & Doctor View',
      'pending_shift_handover': 'Pending Shift Handover',
      'incoming_shift_handover_desc': 'Shift handover from {nurse} for {ward} Ward ({shift} Shift). Please acknowledge.',
      'acknowledge': 'Acknowledge',
      'alert_opd_inflow': 'High Patient Inflow in OPD',
      'alert_ward_capacity': 'Ward A Approaching Capacity',
      'years_short': 'y',
      'gender_male': 'Male',
      'gender_female': 'Female',
      'leave_page': 'Leave Page',
      'stay_on_page': 'Stay on Page',
      'unsaved_clinical_data': 'Unsaved Clinical Session Data',
      'unsaved_patient_reg': 'Unsaved Patient Registration',
      'active_home_visit_body':
          'An active Home Visit Care session is currently in progress. If you navigate away now, any unsaved inputs or form entries will be lost.\n\nDo you want to leave this clinical visit?',
      'leave_registration_body':
          'You are currently filling the patient registration form. If you navigate away now, any unsaved inputs will be lost.\n\nDo you want to leave this page?',
      'edit_patient': 'Edit Patient',
      'complete_profile': 'Complete Profile',
      'book_appointment_desktop': 'Book Appointment',
      'patient_insights': 'Patient Insights',
      'patient_id_label': 'Patient ID',
      'onboarded': 'Onboarded',
      'blood_group_label': 'Blood Group',
      'smoker_tag': 'Smoker',
      'alcohol_tag': 'Alcohol',
      'diabetic_tag': 'Diabetic',
      'active_complaints_tag': 'Active Complaints',
      'general_patient_tag': 'General Patient',
      'gender_other': 'Other',
      'quick_patient_registration': 'Quick Patient Registration',
      'fast_checkin_minimal_details': 'Fast check-in with minimal details',
      'reason_for_visit_optional': 'Reason for Visit (Optional)',
      'reason_for_visit_hint': 'Brief description of symptoms or reason...',
      'register_btn': 'Register',
      'need_full_registration': 'Need full registration with complete details?',
      'please_enter_full_name': 'Please enter Full Name',
      'name_min_chars': 'Name must be at least 3 characters',
      'name_max_chars': 'Full Name cannot exceed 60 characters',
      'email_max_chars': 'Email address cannot exceed 100 characters',
      'please_enter_dob': 'Please enter Date of Birth',
      'please_enter_mobile': 'Please enter Mobile Number',
      'mobile_start_digit': 'Mobile number must start with 6, 7, 8, or 9',
      'mobile_exact_10_digits': 'Mobile number must be exactly 10 digits',
      'please_enter_valid_mobile': 'Please enter a valid Mobile Number',
      'please_select_gender': 'Please select gender',
      'reason_max_chars': 'Reason for visit cannot exceed 100 characters',
      'reason_must_contain_alpha':
          'Reason for visit must contain alphabetical or Tamil text',
      'patient_registered_success': 'Patient Registered Successfully!',
      'phone_already_registered': 'This mobile number is already registered to',
      'discard_unsaved_changes': 'Discard Unsaved Changes?',
      'discard_unsaved_body':
          'You have unsaved form entries. Are you sure you want to discard changes and go back?',
      'stay_on_form': 'Stay on Form',
      'discard_and_leave': 'Discard & Leave',

      // Patient Registration & Clinical Workflow
      'complete': 'Complete',
      'home_visit_care': 'Home Visit Care',
      'home_visit_care_services': 'Home Visit Care & Services',
      'home_visit_care_scheduling': 'Home Visit Care & Scheduling',
      'home_visit_care_scheduling_sub':
          'Schedule home care visits by assigning nurses & patients',
      'home_visit_care_title': 'Home Visit Care & Services',
      'home_visit_care_sub': 'Manage patient home care & billing',
      'schedule_home_visit': 'Schedule Home Visit',
      'manage_home_visit_desc':
          'Manage patient home care, vitals, dressing & attender billing',
      'home_visit_timeline': 'Home Visit Timeline',
      'no_home_visit_records': 'No Home Visit Records Found',
      'no_home_visit_desc':
          'There are no home visits recorded for this patient.',
      'total_visits': 'Total Visits',
      'scheduled': 'Scheduled',
      'scheduled_status': 'Scheduled',
      'status_scheduled': 'Scheduled',
      'in_progress': 'In-Progress',
      'completed_status': 'Completed',
      'total': 'Total',
      'all_dates': 'All Dates',
      'tomorrow': 'Tomorrow',
      'pick_date': 'Pick Date',
      'search_patient_hint': 'Search patient, patient ID, visit #...',
      'search_patient_admin_hint':
          'Search patient, patient ID, nurse, visit #...',
      'no_home_visits_found': 'No home visits found matching search or filter.',
      'view_summary': 'View Summary',
      'execute_visit': 'Execute Visit',
      'resume_visit': 'Resume Visit',
      'stop_care_plan': 'Stop Care Plan',
      'nurse_label_prefix': 'Nurse:',
      'nurse_colon': 'Nurse: ',
      'attender_verification_done': 'Attender verification completed on {date}',
      'patient_label': 'Patient:',
      'edit_entry': 'Edit Entry',
      'delete_entry': 'Delete Entry',
      'save_schedule_config': 'Save Schedule Config',
      'vitals_schedule_updated': 'Vitals schedule configuration updated successfully!',
      'home_visit_details': 'Home Visit Details',
      'visit_not_found': 'Visit not found or failed to load.',
      'tab_kit_devices': 'Kit & Devices',
      'tab_vitals': 'Vitals',
      'tab_nursing_care': 'Nursing Care & Dressing',
      'tab_meds_consumables': 'Meds & Consumables',
      'tab_photo_evidence': 'Photo Evidence',
      'tab_live_summary': 'View Live Summary',
      'select_add_kit_header': 'Select & Add Kit Items & Medical Devices Used',
      'select_add_kit_sub':
          'Add the kit items or medical devices used during this visit.',
      'add_kit_box_header': 'Add Kit Device / Item Used During Visit',
      'kit_device_item': 'Kit / Device Item',
      'select_kit_item_hint': 'Select Kit Item / Device',
      'category': 'Category',
      'add_kit_item': 'Add Kit Item',
      'adding': 'Adding...',
      'carried_used_kit_list': 'Carried & Used Kit Devices List',
      'items': 'Items',
      'qty': 'Qty',
      'unsaved_form_data': 'Unsaved Form Data',
      'unsaved_form_leave_confirm':
          'Do you want to leave this page? Any unsaved form data or entries will be lost.',
      'stop_discontinue_care': 'Stop / Discontinue Care',
      'stop_care_short': 'Stop Care',
      'visit_num_label': 'Visit #:',
      'date_label': 'Date:',
      'back_to_patients': 'Back to Patients',
      'complete_patient_profile': 'Complete Patient Profile',
      'edit_patient_profile': 'Edit Patient Profile',
      'fill_patient_info_history':
          'Fill in patient information and medical history',
      'update_patient_info_history':
          'Update patient information and medical history',
      'basic_details': 'Basic Details',
      'medical_intake': 'Medical Intake',
      'lifestyle_data': 'Lifestyle Data',
      'review': 'Review',
      'full_name': 'Full Name',
      'enter_patient_full_name': "Enter patient's full name",
      'date_of_birth': 'Date of Birth',
      'gender': 'Gender',
      'select_gender': 'Select gender',
      'enter_mobile_number': 'Enter Mobile Number',
      'emergency_contact_name': 'Emergency Contact Name',
      'enter_name': 'Enter name',
      'relation': 'Relation',
      'enter_relation': 'Enter Relationship',
      'emergency_mobile_number': 'Emergency Mobile Number',
      'address_line_1': 'Address Line 1',
      'enter_address_line_1': 'Enter Address Line 1',
      'address_line_2': 'Address Line 2',
      'enter_address_line_2': 'Enter Address Line 2',
      'district': 'District',
      'select_district': 'Select district',
      'pincode': 'Pincode',
      'enter_pincode': 'Enter Pincode',
      'next': 'Next',
      'prev': 'Prev',
      'previous': 'Previous',
      'height_cm': 'Height (cm)',
      'weight_kg': 'Weight (kg)',
      'bp_systolic': 'BP Systolic (mmHg)',
      'bp_diastolic': 'BP Diastolic (mmHg)',
      'sugar_level': 'Sugar Level (mg/dL)',
      'temperature_f': 'Temperature (°F)',
      'blood_group': 'Blood Group',
      'select_blood_group': 'Select blood group',
      'allergies': 'Allergies',
      'chronic_conditions': 'Chronic Conditions',
      'reason_for_visit': 'Reason for Visit',
      'past_medical_history': 'Past Medical History',
      'smoking_status': 'Smoking Status',
      'alcohol_status': 'Alcohol Status',
      'occupation': 'Occupation',
      'hobbies': 'Hobbies',
      'food_habits': 'Food Habits',
      'physical_activity': 'Physical Activity',
      'quick_register': 'Quick Register',
      'standard_register': 'Standard Register',

      // Password Recovery
      'forgot_password_title': 'Forgot Password',
      'forgot_password_subtitle':
          'Enter your registered email address to receive a verification OTP.',
      'send_otp': 'Send Verification Code',
      'enter_otp': 'Enter Verification Code',
      'resend_otp': 'Resend Code',
      'verify_otp': 'Verify & Proceed',
      'new_password': 'New Password',
      'confirm_password': 'Confirm New Password',
      'reset_password': 'Reset Password',
      'back_to_sign_in': 'Back to Sign In',
      'password_reset_success': 'Password has been reset successfully!',

      // Nurse Module - Profile & Settings
      'overview_profile_desc':
          'Overview of your professional details and settings',
      'edit_profile': 'Edit Profile',
      'save_profile': 'Save Profile',
      'save_changes': 'Save Changes',
      'professional_details': 'Professional Details',
      'qualification': 'Qualification',
      'nursing_registration_number': 'Nursing Registration Number',
      'years_of_experience': 'Years of Experience',
      'registration_certificate': 'Registration Certificate',
      'registration_certificate_doc': 'Registration Certificate Document',
      'view_certificate': 'View Certificate',
      'choose_file': 'Choose File',
      'no_certificate_uploaded': 'No certificate uploaded',
      'no_certificate_yet': 'No certificate uploaded yet',
      'bio_summary': 'Bio Summary',
      'bio_summary_hint': 'Share a brief summary of your expertise...',
      'profile_summary': 'Profile Summary',
      'profile_summary_hint': 'Share a brief summary of your expertise...',
      'enter_bio_summary': 'Please enter your bio / professional summary',
      'exit': 'Exit',
      'exit_action': 'Exit',
      'head_nurse': 'Head Nurse',
      'procedure_charge_breakdown': 'Procedure Charge Breakdown:',
      'per_procedure': 'per procedure',
      'total_procedure_charge': 'Total Procedure Charge',
      'procedure_consumables': 'Procedure Consumables',
      'add_manually': 'Add Manually',
      'no_mapped_consumables_hint':
          'No pre-mapped consumables for this procedure. Click "+ Add Consumable Manually" above to add items.',
      'consumable_item': 'Consumable Item',
      'qty_per_proc': 'Qty / Proc',
      'required_qty': 'Required Qty',
      'procedure_base_charge': 'Procedure Base Charge:',
      'total_consumables_cost': 'Total Consumables Cost:',
      'grand_total_price': 'Grand Total Price:',
      'add_consumable_item': 'Add Consumable Item',
      'add_consumable': 'Add Consumable',
      'consumable_name': 'Consumable Name',
      'select_or_type_consumable_hint': 'Select or type consumable name',
      'please_enter_consumable_name': 'Please select or enter consumable name',
      'locked_by_catalog': 'Locked by catalog',
      'price_max_50000': 'Price (Max ₹50,000)',
      'price_locked_catalog_tooltip':
          'Price is locked for existing catalog items',
      'charge_per_proc_hint': 'Charge per procedure (Max ₹100,000)',
      'pc': 'Pc',
      'pair': 'Pair',
      'box': 'Box',
      'roll': 'Roll',
      'bottle': 'Bottle',
      'strip': 'Strip',
      'kit': 'Kit',
      'consumable_name_min_chars':
          'Consumable name must be at least 3 characters',
      'consumable_name_alphabet_mandatory':
          'Consumable name must contain alphabetical or Tamil characters and cannot consist solely of numbers or symbols',
      'consumable_name_no_special_chars':
          'Special characters are not allowed in consumable item name',
      'unit_price_bounds_error': 'Unit price must be between ₹0 and ₹50,000',
      'procedure_name_min_chars':
          'Procedure name must be between 3 and 60 characters',
      'procedure_name_alphabet_mandatory':
          'Procedure name must contain alphabetical or Tamil characters and cannot consist solely of numbers or symbols',
      'procedure_name_invalid_chars':
          'Procedure name contains invalid special characters',
      'procedure_charge_bounds_error':
          'Procedure charge must be a valid amount between ₹0 and ₹1,00,000',
      'required_qty_bounds_error':
          'Required quantity must be between 1 and 999',
      'profile_updated_success': 'Profile updated successfully!',
      'error_saving_profile': 'Error saving profile',
      'shift_type': 'Shift Type',
      'slot_start_time': 'Shift Start Time',
      'slot_end_time': 'Shift End Time',
      'working_days': 'Working Days',
      'weekly_off_days': 'Weekly Off Days',
      'open_in_new_tab': 'Open in new tab',
      'remove_document': 'Remove Document',
      'selected_file_size': 'Selected file size',
      'uploaded_file_size': 'Uploaded file size',

      // Nurse Module - OPD Assistance
      'opd_assistance': 'OPD Assistance',
      'today_opd_pipeline': "Today's OPD Pipeline",
      'walk_in': 'Walk-in',
      'new_walk_in_entry': 'New Walk-in Entry',
      'waiting_queue': 'Waiting Queue',
      'tab_confirmed': 'Confirmed',
      'tab_waiting': 'Waiting',
      'tab_consulting': 'Consulting',
      'tab_completed': 'Completed',
      'tab_cancelled': 'Cancelled',
      'consulting_queue': 'Consulting',
      'lab_orders': 'Lab Orders',
      'pharmacy_status': 'Pharmacy Status',
      'triage': 'Triage',
      'record_vitals': 'Record Vitals',
      'call_patient': 'Call Patient',
      'mark_in_consultation': 'Mark In Consultation',
      'queue_status': 'Queue Status',
      'search_opd_hint': 'Search patient name, ID, or phone...',
      'reset_filters': 'Reset Filters',
      'vitals_recorded_success': 'Vitals recorded successfully!',
      'patient_called': 'Patient called to consultation room',
      'consultation_started': 'Consultation marked as started',

      // Nurse Module - IPD Station & Management
      'ipd_station': 'IPD Management',
      'wards_and_beds': 'Wards & Beds',
      'admitted_patients': 'Admitted Patients',
      'bed_occupancy': 'Bed Occupancy',
      'occupied': 'Occupied',
      'available': 'Available',
      'maintenance': 'Maintenance',
      'admit_to_bed': 'Admit to Bed',
      'nurse_notes': 'Nursing Notes',
      'medication_admin': 'Medication Admin',
      'shift_handover': 'Shift Handover',
      'discharge_patient': 'Discharge Patient',
      'patient_info': 'Patient Information',
      'progress_notes': 'Progress Notes',
      'medication_schedule': 'Medication Schedule',
      'doctor_orders': 'Doctor Orders',
      'icu_alerts': 'ICU / Emergency Alerts',
      'add_progress_note': 'Add Progress Note',
      'record_dose': 'Record Dose',
      'dose_given': 'Given',
      'dose_missed': 'Missed',
      'dose_delayed': 'Delayed',
      'respiratory_rate': 'Respiratory Rate',
      'vitals_history': 'Vitals History',
      'vital_signs': 'Vital Signs',
      'lab_reports': 'Lab Reports',
      'care_plan': 'Care Plan',

      // Nurse Module - OT Management
      'ot_pipeline': 'OT Management',
      'today_ot_pipeline': "Today's OT Pipeline",
      'scheduled_surgeries': 'Scheduled Surgeries',
      'in_surgery': 'In Progress',
      'post_op_care': 'Post-Op Care',
      'safety_checklist': 'Surgical Safety Checklist',
      'surgeon': 'Surgeon',
      'anesthetist': 'Anesthetist',
      'ot_room': 'OT Room',
      'pre_op_vitals': 'Pre-Op Vitals',
      'post_op_notes': 'Post-Op Notes',

      // Nurse Module - Appointments & Booking
      'manage_appointments_desc': 'Manage and schedule patient appointments',
      'list_view': 'List',
      'calendar_view': 'Calendar',
      'doctor_view': 'Doctor',
      'confirmed': 'Confirmed',
      'waiting': 'Waiting',
      'book_new_appointment': 'Book New Appointment',
      'select_department': 'Select Department',
      'appointment_date': 'Appointment Date',
      'time_slot': 'Time Slot',
      'visit_type': 'Visit Type',
      'confirm_booking': 'Confirm Booking',
      'no_available_slots': 'No available slots for this date',

      // Nurse Module - Doctors Directory
      'departments': 'Departments',
      'no_doctors_found': 'No doctors found matching your criteria.',
      'doctor_singular': 'doctor',
      'doctors_plural': 'doctors',
      'patients_attended': 'Patients Attended',
      'shift_timing': 'Shift Timing',
      'view_profile': 'View Profile',

      // Nurse Module - Overlays & Search
      'matching_patients': 'Matching Patients',
      'no_matching_patients': 'No matching patients found',
      'book': 'Book',
      'quick_search': 'Quick search...',
      'search_patients_placeholder': 'Search patients by name, ID, phone, or actions...',
      'to_close': 'to close',
      'high_risk': 'High Risk',
      'hypertension': 'Hypertension',
      'view_details': 'View Details',
      'book_appt': 'Book Appt.',
      'book_pediatric': 'Book Pediatric',
      'not_provided': 'Not Provided',
      'current_vitals': 'Current Vitals',
      'medical_history': 'Medical History',
      'visits_timeline': 'Visits Timeline',
      'consultations': 'Consultations',
      'chief_complaints': 'Chief Complaints',
      'back_to_profile': 'Back to Profile',
      'quick_tag': 'Quick',
      'smoking': 'Smoking',
      'alcohol_usage': 'Alcohol Usage',
      'start_new_consultation': 'Start New Consultation',
      'edit_consultation': 'Edit Consultation',
      'refresh_timeline': 'Refresh Timeline',
      'refresh_home_visits': 'Refresh Home Visits',
      'no_consultations_recorded': 'No consultations recorded',
      'date_and_time_header': 'Date & Time',
      'consultation_details_header': 'Consultation Details',
      'problem_label': 'Problem',
      'leading_questions_label': 'Leading Questions',
      'history_label': 'History',
      'examination_label': 'Examination',
      'family_history_label': 'Family History',
      'social_history_label': 'Social History',
      'allergies_label': 'Allergies',
      'procedure_label_grid': 'Procedure',
      'diagnosis_word': 'Diagnosis',
      'plan_label': 'Plan',
      'medications_label': 'Medications',
      'lab_tests_label': 'Lab Tests',
      'referral_label': 'Referral',
      'documents_label': 'Documents',
      'comments_label': 'Comments',
      'to_doctor_label': 'To Doctor:',
      'dept_label': 'Dept:',
      'notes_colon': 'Notes:',
      'doctor_word': 'Doctor',
      'complaint_word': 'Complaint',
      'prescription_word': 'Prescription',
      'nurse_label_prefix': 'Nurse:',
      'start_time_label': 'Start Time:',
      'end_time_label': 'End Time:',

      // Home Visit Execution Screen
      'ready_to_complete_visit': "Ready to Complete Today's Visit?",
      'ready_to_complete_sub':
          "Click to capture attender signature, generate the itemized billing invoice, and mark today's home visit as Completed.",
      'end_todays_visit': "End Today's Visit",
      'session_summary_tracker': "Today's Session Summary & Real-Time Tracker",
      'session_label': 'Session',
      'nurse_label': 'Nurse',
      'status_in_progress': 'IN-PROGRESS',
      'kit_devices_stat': 'Kit Devices',
      'vitals_log_stat': 'Vitals Log',
      'care_notes_stat': 'Care Notes',
      'meds_procedures_stat': 'Meds & Procedures',
      'photos_stat': 'Photos',
      'attender_verification_stat': 'Attender Verification',
      'pending_status': 'Pending',
      'added_suffix': 'Added',
      'today_entries_suffix': 'Today Entries',
      'today_photos_suffix': 'Today Photos',
      'meds_procedures_count': 'Meds / Procedures',
      'carried_used_kit_devices_title': '1. Carried & Used Kit Devices',
      'quantity_used': 'Quantity Used',
      'total_qty': 'Total Qty',
      'photo_evidence_upload_gallery':
          'Timestamped Photo Evidence Upload & Gallery',
      'upload_photo_evidence': 'Upload Timestamped Photo Evidence',
      'photo_category': 'Photo Category',
      'select_photo_category': 'Select Photo Category',
      'photo_evidence_file': 'Photo Evidence File',
      'click_to_browse_upload':
          'Click to Browse & Upload Image (JPG, JPEG, PNG - Max 15MB)',
      'browse_file': 'Browse File',
      'photo_category_mandatory':
          'Photo category is mandatory. Please select a category.',
      'photo_category_required': 'Please select a Photo Category.',
      'photo_file_mandatory':
          'Photo evidence image file is mandatory. Please choose a file.',
      'photo_file_required':
          'Please select an image file to upload (JPG, JPEG, PNG).',
      'invalid_file_format_with_name':
          'Invalid File Format! "{name}" is not a supported image format. Allowed formats: JPG, JPEG, PNG.',
      'invalid_file_format_not_supported':
          'Invalid File Format! "{name}" is not supported. Allowed formats: JPG, JPEG, PNG.',
      'invalid_image_format_allowed_only':
          'Invalid image format! Only JPG, JPEG, and PNG files are supported.',
      'file_size_exceeds_15mb':
          'File size exceeds the 15 MB limit ({size}). Please select an image under 15 MB.',
      'file_size_exceeds_15mb_general':
          'File size exceeds the 15 MB limit. Please select an image under 15 MB.',
      'photo_evidence_uploaded_success':
          'Photo evidence uploaded successfully!',
      'caption_min_length': 'Caption must be at least 3 characters if provided',
      'caption_max_length': 'Caption cannot exceed 100 characters',
      'caption_must_contain_letters':
          'Caption must contain letters or Tamil characters and cannot consist solely of numbers',
      'caption_no_special_chars':
          'Special characters are not allowed in caption',
      'selected_photo_preview': 'Selected Photo Preview',
      'selected_image': 'Selected Image',
      'remove_image': 'Remove Image',
      'done': 'Done',
      'preview': 'Preview',
      'change': 'Change',
      'remove': 'Remove',
      'delete_photo_evidence_confirm_title': 'Delete Photo Evidence?',
      'delete_photo_evidence_confirm_msg':
          'Are you sure you want to delete this captured photo evidence? This action cannot be undone.',
      'photo_evidence_deleted_successfully':
          'Photo evidence deleted successfully',
      'failed_to_delete_photo_evidence': 'Failed to delete photo evidence',
      'captured_photo_gallery_title':
          'Captured Timestamped Photo Evidence Gallery',
      'just_now': 'Just now',
      'image_unavailable': 'Image unavailable',
      'uploaded_evidence': 'Uploaded Evidence',
      'choose_file_pdf_image': 'Choose File (PDF/Image)',
      'photo_notes_caption': 'Photo Notes / Caption (Optional)',
      'photo_notes_hint':
          'e.g. Wound cleaned and dressing applied intact (Max 100 chars)',
      'upload_photo_evidence_btn': 'Upload Photo Evidence',
      'no_records_found': 'No records found',
      'no_photo_evidence_yet':
          'No photo evidence uploaded yet for this session.',
      'log_administered_meds_proc': 'Log Administered Medicines & Procedures',
      'add_medicine_btn': 'Add Medicine',
      'add_procedure_item_btn': 'Add Procedure Item',
      'medicines_history': 'Medicines History',
      'procedures_history': 'Procedures History',
      'no_medicines_recorded_yet':
          'No medicines recorded yet for this session.',
      'no_procedures_recorded_yet':
          'No procedures recorded yet for this session.',
      'nursing_notes_care_activities': 'Nursing Notes & Care Activities',
      'record_nursing_care_entry': 'Record Nursing Care Entry',
      'nursing_notes_observations': 'Nursing Notes & Observations',
      'enter_clinical_observations':
          'Enter clinical observations, general health condition, and comments...',
      'dressing_procedures_details': 'Dressing Procedures & Wound Care Details',
      'describe_wound_site':
          'Describe wound site, cleaning agent used, sterile dressing applied, etc.',
      'nail_trimming_hygiene':
          'Nail Trimming & Hygiene Care Activity Performed',
      'check_nail_trimming':
          'Check if nail trimming or foot care was performed during visit.',
      'nursing_care_history': 'Nursing Care History',
      'no_nursing_care_recorded':
          'No nursing care activities recorded yet for this session.',
      'save_care_entry': 'Save Care Entry',
      'saving': 'Saving...',
      'record_patient_vitals_entry': 'Record Patient Vitals Entry',
      'track_manage_vitals':
          'Track and manage patient vital signs during the visit.',
      'add_vitals_entry_btn': 'Add Vitals Entry',
      'patient_vitals_history_log': 'Patient Vitals History Log',
      'no_vitals_recorded_yet': 'No vital signs recorded yet for this session.',

      // Book Appointment Form
      'back_to_appointments': 'Back to Appointments',
      'book_appointment_sub': 'Schedule a new appointment for a patient',
      'select_patient_req': 'Select Patient *',
      'collect_vitals': 'Collect vitals',
      'sugar_level_plain': 'Sugar Level',
      'visit_details': 'Visit Details',
      'appointment_type_req': 'Appointment Type *',
      'select_appointment_type': 'Select Appointment Type',
      'appointment_type_required': 'Appointment Type is required',
      'reason_req': 'Reason *',
      'reason_hint': 'e.g. Regular check-up, fever, etc.',
      'department_doctor': 'Department & Doctor',
      'department_req': 'Department *',
      'select_doctor_req': 'Select Doctor *',
      'no_doctors_available': 'No doctors available',
      'date_and_time': 'Date & Time',
      'appointment_date_req': 'Appointment Date *',
      'available_time_slots_req': 'Available Time Slots *',
      'no_slots_today': 'No more slots available for today',
      'appointment_summary': 'Appointment Summary',
      'patient_name_label': 'Patient',
      'patient_vitals_label': 'Patient Vitals',
      'doctor_label': 'Doctor',
      'date_heading': 'Date',
      'time_heading': 'Time',
      'type_heading': 'Type',
      'appointment_booked_success': 'Appointment Booked Successfully!',
      'uploading': 'Uploading...',
      'updating': 'Updating...',
      'processing': 'Processing...',
      'record_medicine_item': 'Record Medicine Item',
      'edit_medicine_item': 'Edit Medicine Item',
      'medicine_type_req': 'Medicine Type *',
      'regular': 'Regular',
      'stat': 'STAT',
      'stat_single_dose': 'STAT (Immediate Single Dose)',
      'medicine_name_req': 'Medicine Name *',
      'select_medicine_hint': 'Select or type medicine (e.g. Paracetamol)',
      'please_enter_medicine_name': 'Please select or enter medicine name',
      'please_select_given_time_stat':
          'Please select Given Time for STAT medicine',
      'select_food_relation': 'Select Food Relation',
      'qty_req': 'Qty *',
      'food_relation': 'Food Relation',
      'after_food': 'After Food',
      'before_food': 'Before Food',
      'with_food': 'With Food',
      'frequency': 'Frequency',
      'frequency_req': 'Frequency (1 - 0 - 1 - 0) *',
      'duration': 'Duration',
      'given_time_req': 'Given Time *',
      'days': 'Days',
      'morning_abbr': 'M',
      'afternoon_abbr': 'A',
      'evening_abbr': 'E',
      'night_abbr': 'N',
      'stat_single_dose_display': 'STAT - Single Dose',
      'save_medicine_item': 'Save Medicine Item',
      'update_medicine_item': 'Update Medicine Item',
      'record_procedure_item': 'Record Procedure Item',
      'edit_procedure_item': 'Edit Procedure Item',
      'procedure_name_req': 'Procedure Name *',
      'select_procedure_hint':
          'Select or type procedure (e.g. Diaper Change, Wound Dressing)',
      'procedure_charge': 'Procedure Charge (₹)',
      'save_procedure_item': 'Save Procedure Item',
      'update_procedure_item': 'Update Procedure Item',
      'record_patient_vital_signs': 'Record Patient Vital Signs',
      'update_patient_vital_signs': 'Update Patient Vital Signs',
      'systolic_bp_req': 'Systolic BP (mmHg) *',
      'diastolic_bp_req': 'Diastolic BP (mmHg) *',
      'pulse_rate_req': 'Pulse Rate (bpm) *',
      'temperature_req': 'Temperature (°F) *',
      'spo2_req': 'SpO2 (%) *',
      'blood_sugar_label': 'Blood Sugar (mg/dL)',
      'weight_label': 'Weight (kg)',
      'height_label': 'Height (cm)',
      'save_vitals_entry': 'Save Vitals Entry',
      'update_vitals_entry': 'Update Vitals Entry',
      'attender_full_name_req': 'Attender Full Name *',
      'attender_relationship_req': 'Attender Relationship *',
      'attender_signature_pad_req': 'Attender Digital Signature Pad *',
      'draw_signature_here': 'Draw attender signature here',
      'draw_signature_hint':
          'Draw attender signature here with mouse or touch...',
      'clear_signature': 'Clear Signature',
      'end_visit_attender_verification': 'End Visit & Attender Verification',
      'complete_visit_create_invoice': 'Complete Visit & Create Invoice',
      'verify_visit_generate_invoice':
          'Verify Visit & Generate Billing Invoice',
      'home_visit_completed_verified': 'Home Visit Completed & Verified',
      'visit_completed_invoice_generated':
          "Today's home visit marked as Completed & invoice generated!",
      'visit_complete_invoice_failed':
          'Failed to complete visit and generate invoice. Please try again.',
      'verified_attender_name': 'Verified Attender Name',
      'all_entries': 'All Entries',
      'todays_entries': "Today's Entries",
      'abnormal_vitals': 'Abnormal Vitals',
      'todays_hourly_vitals_title': "2. Today's Hourly Vitals Log",
      'no_vitals_logged_today': 'No vitals logged today in Vitals tab.',
      'recorded_at': 'Recorded At',
      'todays_nursing_care_title': "3. Today's Nursing Care & Dressing Records",
      'no_care_recorded_today':
          'No care activities recorded today in Nursing Care & Dressing tab.',
      'todays_meds_procedures_title':
          "4. Today's Medicines & Recorded Procedures",
      'no_meds_logged_today':
          'No medicines or procedures logged today in Meds & Consumables tab.',
      'todays_photo_evidence_title': "5. Today's Photo Evidence",
      'no_photos_uploaded_today':
          'No photo evidence uploaded today in Photo Evidence tab.',
      'patient_attender_verification_title':
          'Patient Attender Verification & Digital Signature',
      'attender_verification_sub':
          'Please record the attender details, care feedback, and obtain their signature to end the visit session and generate the billing invoice.',
      'relationship_label': 'Relationship',
      'generating_invoice': 'Generating Auto-Billing Invoice...',
      'voice_to_text': 'Voice to Text',
      'stop_voice_input': 'Stop Voice',
      'speak_in_tamil': 'Speak in Tamil',
      'speak_in_english': 'Speak in English',

      // View Summary & Care History Timeline
      'daily_home_nursing_care_history': 'Daily Home Nursing Care History',
      'select_day_session_card_desc':
          'Select a Day Session Card below to view full details.',
      'recorded_care_sessions_timeline': 'Recorded Care Sessions Timeline:',
      'day_caps': 'DAY',
      'day_label': 'Day',
      'care_session': 'Care Session',
      'total_bill': 'Total Bill:',
      'view_day_details': 'View Day {day} Details',
      'back_to_all_sessions_overview': 'Back to All Sessions Overview',
      'care_session_verified_billed': 'Care Session Verified & Billed',
      'home_visit_care_discontinued_stopped':
          'Home Visit Care Discontinued / Stopped',
      'verified': 'Verified',
      'stopped': 'Stopped',
      'scheduled_status': 'Scheduled',
      'care_plan_stopped_desc':
          'Care plan stopped/discontinued for this patient.',
      'session_locked_billed_msg':
          'All vitals, nursing procedures, medicines, evidence & attender signature are locked & billed for {date}. Execute Visit unlocks at 7:00 AM on the next scheduled date.',
      'invoice_num_label': 'Invoice #:',
      'payment_status_label': 'Payment Status:',
      'total_amount_label': 'Total Amount:',
      'view_itemized_invoice': 'View Itemized Invoice',
      'billing_pending': 'Billing & Invoice: Not Generated',
      'billing_pending_desc': 'Generate official invoice for base visit, care procedures, and supplies.',
      'generate_bill_invoice': 'Generate Bill & Invoice',
      'generate_bill': 'Generate Bill',
      'view_invoice': 'View Invoice',
      'unbilled': 'Unbilled',
      'enter_valid_fee': 'Please enter a valid amount (₹0 - ₹50,000)',
      'patient_attender_overview': 'Patient & Attender Overview',
      'scheduled_date_label': 'Scheduled Date',
      'assigned_nurse_label': 'Assigned Nurse',
      'verified_attender_label': 'Verified Attender',
      'attender_relation_label': 'Attender Relation',
      'signed_at_label': 'Signed At',
      'visit_address_label': 'Visit Address',
      'recorded_hourly_vitals_log': 'Recorded Hourly Vitals Log',
      'no_vitals_recorded_day': 'No vitals recorded for Day {day} ({date}).',
      'bp_unit': 'BP (mmHg)',
      'pulse_unit': 'Pulse (bpm)',
      'spo2_unit': 'SpO2 (%)',
      'temp_unit': 'Temp (°F)',
      'sugar_unit': 'Sugar (mg/dL)',
      'nursing_care_procedure_records': 'Nursing Care & Procedure Records',
      'no_nursing_care_recorded_day':
          'No nursing care notes or dressing procedures recorded for Day {day} ({date}).',
      'recorded_on_label': 'Recorded on:',
      'nursing_notes_label': 'Nursing Notes',
      'dressing_procedure_label': 'Dressing Procedure',
      'nail_trimming_hygiene_label': 'Nail Trimming / Hygiene Care',
      'other_care_activities_label': 'Other Care Activities',
      'administered_medicines_consumables':
          'Administered Medicines & Consumables',
      'no_meds_consumables_recorded_day':
          'No medicines or consumables administered for Day {day} ({date}).',
      'medicines_administered_label': 'Medicines Administered:',
      'consumables_used_label': 'Consumables Used:',
      'qty_prefix': 'Qty:',
      'freq_prefix': 'Freq:',
      'duration_prefix': 'Duration:',
      'given_time_prefix': 'Given Time:',
      'timestamped_photo_evidence_gallery':
          'Timestamped Photo Evidence Gallery',
      'no_photos_uploaded_day':
          'No timestamped photo evidence uploaded for Day {day} ({date}).',
      'evidence_label': 'Evidence',
      'unpaid': 'Unpaid',
      'discharge_summary_card': 'Discharge Summary Card',
      'gender_age_label': 'Gender / Age',
      'years_abbr': 'yrs',
      'treating_doctor_label': 'Treating Doctor',
      'bed_number_label': 'Bed Number',
      'admission_date_label': 'Admission Date',
      'discharge_date_label': 'Discharge Date',
      'discharge_advice_summary_label': 'Discharge Advice & Summary:',
      'no_summary_recorded': 'No summary recorded.',
      'net_total_bill_amount': 'Net Total Bill Amount:',
      'close_and_complete': 'Close & Complete',
      'home_visit_billing_invoice': 'Home Visit Billing Invoice',
      'itemized_service_care_charges': 'Itemized Service & Care Charges:',
      'service_item_description': 'Service / Item Description',
      'unit_price': 'Unit Price',
      'subtotal_header': 'Subtotal',
      'visit_attender_feedback': 'Visit & Attender Feedback',
      'home_visit_consultation_fee': 'Home Visit Consultation Fee (₹)',
      'consultation_fee_label': 'Consultation & Nursing Fee',
      'edit_consultation_fee': 'Edit Consultation Fee',
      'fee_amount_label': 'Fee Amount (₹)',
      'fee_required': 'Please enter consultation fee',
      'enter_valid_fee': 'Please enter a valid amount (₹0 - ₹50,000)',
      'fee_updated_success': 'Consultation fee updated successfully',
      'stop_home_visit_care_title': 'Stop Home Visit Care',
      'terminate_cancel_care_plan': 'Terminate & Cancel Care Plan',
      'stop_care_plan_warning':
          'Filling this form will stop all further home visit care for {patient} and cancel the active care plan.',
      'select_reason_to_stop': 'Select Reason to Stop Care *',
      'select_reason_hint': 'Select Reason',
      'remarks_nurse_handover_notes':
          'Remarks / Nurse Handover Notes (Optional):',
      'stop_notes_hint':
          'Enter details (e.g., patient recovered after 5 days of care and attender requested stop)...',
      'go_back': 'Go Back',
      'confirm_stop_care': 'Confirm Stop Care',
      'stopping_care': 'Stopping Care...',
      'rel_father': 'Father',
      'rel_mother': 'Mother',
      'rel_son': 'Son',
      'rel_daughter': 'Daughter',
      'rel_spouse': 'Spouse',
      'rel_brother': 'Brother',
      'rel_sister': 'Sister',
      'rel_guardian': 'Guardian',
      'reason_cured': 'Patient Cured / Fully Recovered',
      'reason_patient_requested':
          'Patient / Attender Requested Discontinuation',
      'reason_admitted_hospital': 'Admitted to Hospital / IPD Care',
      'reason_doctor_advice': 'Doctor Advice / Care Plan Completed',
      'reason_relocated': 'Patient Relocated / Not Reachable',
      'reason_financial': 'Financial / Billing Constraints',
      'reason_other': 'Other Reason',
      'attender_label': 'Attender',
      'captured_at_label': 'Captured at',
      'open_image_new_tab': 'Open Image in New Tab',
      'delete_photo_evidence': 'Delete Photo Evidence',
      'close_preview': 'Close Preview',
      'full_image_preview_unavailable': 'Full-size image preview unavailable',
      'uploaded_evidence_file': 'Uploaded Evidence File',
      'stat_given_immediately': 'STAT - Given Immediately (Single Dose)',
      'recorded_time_unspecified': 'Recorded (Time not specified)',

      // Appointments & Clinic Dropdowns
      'appt_type_routine': 'Routine',
      'appt_type_follow_up': 'Follow Up',
      'appt_type_new_visit': 'New Visit',
      'appt_type_scheduled': 'Scheduled',
      'appt_type_emergency': 'Emergency',
      'appt_type_home_visit': 'Home Visit',

      'dept_gen_medicine': 'General Medicine',
      'dept_cardiology': 'Cardiology',
      'dept_pediatrics': 'Pediatrics',
      'dept_orthopedics': 'Orthopedics',
      'dept_dermatology': 'Dermatology',
      'dept_gynecology': 'Gynecology',
      'dept_neurology': 'Neurology',
      'dept_ent': 'ENT',
      'dept_ophthalmology': 'Ophthalmology',
      'dept_dental': 'Dental',
      'dept_psychiatry': 'Psychiatry',
      'dept_surgery': 'General Surgery',

      'status_confirmed': 'Confirmed',
      'status_waiting': 'Waiting',
      'status_in_consultation': 'In Consultation',
      'status_completed': 'Completed',
      'status_no_show': 'No Show',
      'status_cancelled': 'Cancelled',

      // Home Visit Execution Dropdowns
      'photo_cat_dressing_pre': 'Pre-Dressing Wound Photo',
      'photo_cat_dressing_post': 'Post-Dressing Photo',
      'photo_cat_care_activity': 'Care Activity Evidence',
      'photo_cat_general_care': 'General Visit Photo',

      'food_after': 'After Food',
      'food_before': 'Before Food',
      'food_with': 'With Food',

      'freq_once_daily': 'Once Daily (1x/day)',
      'freq_twice_daily': '2 Times/Day (2x/day)',
      'freq_thrice_daily': '3 Times/Day (3x/day)',
      'freq_every_4_hours': 'Every 4 Hours (6x/day)',

      'cat_device': 'Device',
      'cat_equipment': 'Equipment',
      'cat_kit': 'Kit',
      'cat_monitoring_tool': 'Monitoring Tool',
      'cat_accessories': 'Accessories',

      'kit_bp_apparatus': 'BP Apparatus',
      'kit_stethoscope': 'Stethoscope',
      'kit_thermometer': 'Thermometer',
      'kit_glucometer': 'Glucometer Kit',
      'kit_pulse_oximeter': 'Pulse Oximeter',
      'kit_nebulizer': 'Nebulizer Machine',
      'kit_ecg_machine': 'ECG Machine (Portable)',
      'kit_oxygen': 'Oxygen Concentrator / Cylinder',
      'kit_suction': 'Suction Machine',
      'kit_dressing': 'Dressing & Minor Procedure Kit',
      'kit_item_other': 'Other (Type Custom Kit Item...)',
      'session': 'Session',
      'recorded_on': 'Recorded on',
      'meds_short': 'Meds',
      'procedures_short': 'Procedures',
      'meds_administered_today_no_fee':
          'Medicines Administered Today (No Billing Fee):',
      'recorded_procedures_consumables': 'Recorded Procedures & Consumables:',
      'charge': 'Charge',
      'dressing_procedure': 'Dressing Procedure',
      'other_care_activities': 'Other Care Activities',
      'consumables_recorded_today': 'Consumables Recorded Today:',

      // Home Visit List Dropdowns
      'discontinue_reason_cured': 'Patient Cured / Fully Recovered',
      'discontinue_reason_requested':
          'Patient / Attender Requested Discontinuation',
      'discontinue_reason_admitted': 'Admitted to Hospital / IPD Care',
      'discontinue_reason_plan_ended': 'Doctor Advice / Care Plan Ended',
      'discontinue_reason_other': 'Other Reason',
      'stop_discontinue_care_session_title': 'Stop / Discontinue Care Session',
      'stop_care_session_confirm_msg':
          'Are you sure you want to stop/discontinue care session ({session}) for {patient}?',
      'select_discontinuation_reason': 'Select Discontinuation Reason:',
      'search_select_reason': 'Search & Select Reason',
      'additional_notes_remarks_optional':
          'Additional Notes / Remarks (Optional):',
      'reason_notes_hint': 'Enter reason notes (e.g. Cured and recovered)...',
      'select_valid_reason': 'Please select a valid discontinuation reason',
      'stop_care_session_btn': 'Stop Care Session',
      'care_session_stopped_success':
          'Care session ({session}) for {patient} stopped/discontinued successfully.',

      'shift_morning': 'Morning Shift (09:00 AM - 06:00 PM)',
      'shift_night': 'Night Shift (06:00 PM - 09:00 AM)',
      'shift_custom': 'Custom Time',

      // Schedule Home Visit Dialog & Form
      'schedule_new_home_visit': 'Schedule New Home Visit',
      'schedule_home_visit_desc':
          'Assign a nurse and select a patient to schedule a home care visit.',
      'select_patient_label': 'Select Patient:',
      'select_patient_name_id': 'Select Patient (Name & ID):',
      'select_patient_name_id_hint': 'Select Patient (Name & ID)',
      'loading_patients_list': 'Loading patients list...',
      'no_patients_available': 'No patients available to schedule.',
      'select_nurse': 'Select Nurse:',
      'select_nurse_hint': 'Select Nurse',
      'no_address_recorded': 'No address recorded',
      'select_patient_to_view_address': 'Select a patient to view address',
      'scheduled_date': 'Scheduled Date:',
      'shift_scheduled_time': 'Shift & Scheduled Time:',
      'select_shift_time_hint': 'Select Shift / Time',
      'select_custom_scheduled_time': 'Select Custom Scheduled Time',
      'schedule_visit_action': 'Schedule Visit',
      'scheduling_in_progress': 'Scheduling...',
      'select_valid_patient_error':
          'Please select a valid patient to schedule a home visit.',
      'nurse_already_scheduled_warning':
          'Nurse "{nurse}" is already scheduled for "{patient}" on {date} at {time}.',
      'visit_already_scheduled_warning':
          'A home visit is already scheduled for "{patient}" on {date} at {time}. You can schedule another shift (e.g. Night Shift) at a different time.',
      'home_visit_scheduled_success_nurse':
          'Home visit {visitNum} ({time}) scheduled for {patient} with Nurse {nurse}!',
      'home_visit_scheduled_success':
          'Home visit {visitNum} ({time}) scheduled successfully!',
      'failed_to_schedule_visit': 'Failed to schedule home visit.',
      'start_home_visit_session': 'Start Home Visit Session',
      'resume_home_visit_session': 'Resume Home Visit Session',
      'record_visit_start_time_desc':
          'Record visit start time before accessing patient vitals.',
      'confirm_visit_resume_time_desc':
          'Confirm visit resume time before managing patient vitals & care.',
      'session_patient_label': 'Patient',
      'executing_nurse_label': 'Executing Nurse',
      'visit_start_time': 'Visit Start Time',
      'visit_resume_time': 'Visit Resume Time',
      'select_visit_start_time': 'Select Visit Start Time',
      'select_start_time_hint': 'Select Start Time',
      'start_time_required': 'Start time is required',
      'tap_adjust_start_time_hint':
          'Tap to adjust session start time if needed.',
      'start_today_visit_session': "Start Today's Visit Session",
      'record_today_visit_start_time_desc':
          'Record visit start time for today before entering patient vitals & care activities.',
      'submit_start_today_session': "Submit & Start Today's Session",
      'submit_start_visit': 'Submit & Start Visit',
      'submit_resume_visit': 'Submit & Resume Visit',
      'close_visit_session_title': 'Close Visit Session?',
      'close_visit_session_desc':
          'Are you sure you want to close this visit session? Any unsubmitted start time will not be recorded.',
      'close_visit_session_return_desc':
          'Are you sure you want to close this visit session and return to the visits list? Any unsubmitted start time will not be recorded.',
      'stay_in_session': 'Stay in Session',
      'exit_session': 'Exit Session',
      'ai_voice_scribe': 'AI Voice Scribe',
      'ai_voice_scribe_title': 'AI Voice Scribe',
      'ai_voice_scribe_desc':
          'Speak visit notes once to auto-fill vitals, care, medicines, and consumables.',
      'speech_language': 'Speech Language:',
      'tap_mic_to_stop': 'Tap to Stop Dictation',
      'tap_mic_to_speak': 'Tap to Start Dictating',
      'live_transcript_label': 'Spoken Transcript / Manual Notes:',
      'voice_scribe_hint':
          'Example: Patient BP 120/80, pulse 76, sugar 140. Cleaned right foot ulcer with normal saline and applied gauze. Attender Lakshmi satisfied.',
      'analyzing_notes': 'Analyzing with AI...',
      'extract_with_ai': 'Extract with AI',
      'apply_all_tabs': 'Apply to All Tabs',
      'extracted_fields_preview': 'Extracted Fields Preview',
      're_analyze': 'Re-analyze',
      'ai_scribe_applied_success':
          'AI Voice Scribe data applied across all visit tabs!',
      'starting': 'Starting...',
      'search_select_patient': 'Search/Select Patient',
      'no_nurses_available': 'No nurses available to assign.',
      'no_matching_items_found': 'No matching items found',
      'no_results_found': 'No results found',
      'add_item': 'Add "{item}"',

      // Medicine, Procedure, Checklist & Vitals Localization
      'regular_badge': 'Regular',
      'stat_badge': 'STAT',
      'qty_label': 'Qty',
      'food_label': 'Food',
      'freq_label': 'Freq',
      'duration_label': 'Duration',
      'daily_tablet_checklist': 'Daily Tablet Administration Checklist:',
      'days_plan': 'Days Plan',
      'prescribed_added': 'Prescribed/Added',
      'current_visit': 'Current Visit',
      'day': 'Day',
      'today_badge': 'TODAY',
      'locked_badge': 'LOCKED',
      'done_badge': 'DONE',
      'procedure_label': 'Procedure',
      'consumables_label': 'Consumables',
      'charge_per_proc': 'Charge/Proc',
      'total_charge': 'Total Charge',
      'showing_entries': 'Showing',
      'of_entries': 'of',
      'entries_text': 'entries',
      'other_personal_care_activities':
          'Other Personal Care & Nursing Activities',
      'other_personal_care_hint':
          'Catheter care, bed bath assistance, oral hygiene, position changes, etc.',
      'vitals_date_time': 'Date & Time Recorded',
      'vitals_time_gap': 'Time Gap / Duration',
      'vitals_bp': 'BP (mmHg)',
      'vitals_pulse': 'Pulse (bpm)',
      'vitals_temp': 'Temp (°F)',
      'vitals_spo2': 'SpO₂ (%)',
      'vitals_sugar': 'Sugar (mg/dL)',
      'vitals_weight': 'Weight (kg)',
      'vitals_height': 'Height (cm)',
      'initial_entry': 'Initial Entry',

      // Home Visit Care History Labels
      'care_activities_logged': 'Care Activities & Observations Logged',
      'notes_prefix': 'Notes: ',
      'dressing_prefix': 'Dressing: ',
      'nail_trimming_done_badge': '✓ Nail Trimming & Hygiene Done',
      'other_care_prefix': 'Other Care: ',

      // Home Visit Snackbar Messages
      'procedure_recorded_success': 'Procedure recorded successfully',
      'procedure_updated_success': 'Procedure updated successfully',
      'failed_to_save_procedure': 'Failed to save procedure',
      'medicine_updated_success': 'Medicine updated successfully',
      'medicine_recorded_success': 'Medicine recorded successfully',
      'failed_to_save_medicine': 'Failed to save medicine',

      // Attender Verification Form
      'visit_care_feedback_label': 'Visit & Care Feedback / Remarks',
      'feedback_hint': 'Speak or type attender feedback, patient condition, care remarks...',
      'attender_name_hint_full': 'Full Name (Min 3, Max 30 chars)',
      'attender_relation_hint': 'e.g. Son, Spouse, Daughter',
      'recorded_visit_feedback': 'Recorded Visit & Care Feedback',
      'draw_signature_hint_short': 'Draw attender signature here',

      // Quick Feedback Chips
      'chip_patient_stable': 'Patient is stable and comfortable',
      'chip_medication_on_time': 'Medication administered on time',
      'chip_vitals_normal': 'Vitals checked and normal',
      'chip_wound_dressing': 'Wound dressing changed cleanly',
      'chip_attender_satisfied': 'Attender satisfied with home care',
      'chip_patient_diet': 'Patient advised on diet & hydration',
      'chip_catheter_care': 'Catheter & hygiene care provided',

      'items_badge': 'Item(s)',
      'procedures_badge': 'Procedure(s)',

      // Home Visit Care Form Validations
      'enter_bp_systolic_error': 'Please enter Systolic BP',
      'systolic_bp_range_error': 'Please enter Systolic BP between 70-250 mmHg',
      'enter_bp_diastolic_error': 'Please enter Diastolic BP',
      'diastolic_bp_range_error':
          'Please enter Diastolic BP between 40-150 mmHg',
      'enter_pulse_rate_error': 'Please enter Pulse Rate',
      'pulse_rate_range_error': 'Please enter Pulse Rate between 30-250 bpm',
      'enter_temperature_error': 'Please enter Temperature',
      'temperature_range_error': 'Please enter Temperature between 90-115 °F',
      'enter_spo2_error': 'Please enter SpO2',
      'spo2_range_error': 'Please enter SpO2 between 50-100%',
      'blood_sugar_range_error':
          'Please enter Blood Sugar between 30-600 mg/dL',
      'weight_range_error': 'Please enter Weight between 1 to 300 kg',
      'height_range_error': 'Please enter Height between 30 to 250 cm',
      'field_mandatory': 'Mandatory',
      'invalid_pulse': 'Invalid pulse',
      'temp_range_short': '90-115 °F',
      'spo2_range_short': '50-100%',
      'sugar_range_short': '30-600 mg/dL',
      'weight_greater_zero': 'Must be > 0 kg',
      'height_greater_zero': 'Must be > 0 cm',
      'systolic_bp_required_range': 'Systolic BP is required (90-300 mmHg)',
      'diastolic_bp_required_range': 'Diastolic BP is required (50-180 mmHg)',
      'temperature_required_range': 'Temperature is required (90-115 °F)',
      'weight_required_range': 'Weight is required (> 0 kg)',
      'height_required_range': 'Height is required (> 0 cm)',
      'pulse_range_error_40_200': 'Must be 40-200 bpm',
      'spo2_range_error_70_100': 'Must be 70-100%',
      'sugar_range_error_30_600': 'Must be 30-600 mg/dL',
      'nursing_notes_max_500': 'Nursing notes cannot exceed 500 characters',
      'notes_must_contain_letters':
          'Notes must contain alphabetical or Tamil characters and cannot consist solely of numbers or symbols',
      'dressing_max_500': 'Dressing details cannot exceed 500 characters',
      'dressing_must_contain_letters':
          'Dressing details must contain alphabetical or Tamil characters and cannot consist solely of numbers or symbols',
      'dressing_invalid_chars':
          'Dressing details contains invalid special characters',
      'nursing_notes_invalid_chars':
          'Nursing notes contains invalid special characters',
      'personal_care_max_500':
          'Personal care details cannot exceed 500 characters',
      'personal_care_must_contain_letters':
          'Personal care details must contain alphabetical or Tamil characters and cannot consist solely of numbers or symbols',
      'personal_care_invalid_chars':
          'Personal care details contains invalid special characters',
      'enter_at_least_one_care_activity':
          'Please enter at least one nursing note, dressing procedure, or personal care activity',
      'enter_custom_kit_name': 'Please enter a custom kit item name',
      'custom_kit_name_length':
          'Custom kit item name must be between 3 and 60 characters',
      'custom_kit_name_must_contain_letter':
          'Custom kit item name must contain at least one letter',
      'select_valid_kit_device':
          'Please select a valid kit device/item from the list',
      'select_valid_category': 'Please select a valid category',
      'quantity_bounds_error': 'Quantity must be between 1 and 999',
      'kit_item_already_added':
          '"{name}" is already added to this visit. Edit or remove the existing item below.',
      'attender_name_min_chars': 'Attender name must be at least 3 characters',
      'attender_relationship_required': 'Attender relationship is required',
      'attender_signature_required':
          'Attender signature is required to complete the home visit.',
      'attender_name_hint': 'Full Name (Min 3, Max 30 chars)',
      'notes_max_250_chars': 'Notes cannot exceed 250 characters',
      'notes_must_contain_alphabetical':
          'Notes must contain alphabetical characters if provided',
      'nursing_care_saved_success':
          'Nursing care details saved successfully! Form cleared for new entries.',
      'failed_to_save_nursing_care': 'Failed to save nursing care details',
      'patient_vitals_recorded_success': 'Patient vitals recorded successfully',
      'patient_vitals_updated_success': 'Patient vitals updated successfully',
      'patient_record_added_success': 'Patient record added successfully',
      'patient_vitals_added_success': 'Patient vitals added successfully',
      'vitals_updated_success': 'Vitals updated successfully',
      'vitals_entry_deleted_success': 'Vitals entry deleted successfully',
      'failed_to_save_vitals': 'Failed to save vitals',
      'failed_to_record_vitals': 'Failed to record vitals',
      'vitals_slot_updated_success': 'Vitals for {slot} updated successfully!',
      'vitals_slot_recorded_success': 'Vitals for {slot} recorded successfully!',
      'delete_vitals_entry_title': 'Delete Vitals Entry',
      'confirm_delete_vitals_msg': 'Are you sure you want to delete this recorded vitals entry?',
      'update_slot_vitals_btn': 'Update {slot} Vitals',
      'save_slot_vitals_btn': 'Save {slot} Vitals',
      'record_vitals_slot_title': 'Record Vitals — {slot} Slot',
      'vitals_schedule_settings_title': 'Configure Vitals Schedule Settings',
      'vitals_schedule_settings_desc': 'Define the monitoring window and minimum interval between vitals submissions:',
      'attender_name_min_valid': 'Please enter valid attender name (min 3 chars).',
      'attender_name_full_min_valid': 'Please enter attender full name (min 3 chars).',
      'attender_relationship_specify': 'Please specify attender relationship.',
      'kit_device_added_success': 'Kit item / device added successfully',
      'failed_to_add_kit_item': 'Failed to add kit item',
      'no_kit_items_added': 'No kit items or medical devices added yet.',
      'no_kit_items_kit_tab':
          'No kit items or medical devices added yet in Kit & Devices tab.',
      'custom_kit_item_label': 'Custom Kit Item Name',
      'custom_kit_device_hint': 'Enter Custom Kit Item / Device Name *',
      'custom_kit_name_hint': 'Enter Custom Kit Item Name *',
      'remove_kit_item': 'Remove Kit Item',
      'entries_count': '{count} Entry(ies)',
      'select_valid_option': 'Please select a valid option from the list',
      'select_add_devices_subtitle': 'Select and add devices using the form above.',
      'remove_kit_item_confirm': 'Are you sure you want to remove "{name}"?',

      // Nurse Module Localization
      'invalid_file_format_cert':
          'Invalid file format. Only PDF, JPG, JPEG, and PNG files are allowed.',
      'file_exceeds_5mb':
          'File exceeds 5MB limit. Please choose a smaller file.',
      'bio_must_contain_letters':
          'Bio / Professional Summary must contain letters and cannot consist only of special characters or numbers.',
      'special_chars_not_allowed': 'Special characters are not allowed',
      'special_chars_not_allowed_bio':
          'Special characters are not allowed in Bio / Professional Summary.',
      'bio_max_chars':
          'Bio / Professional Summary cannot exceed 255 characters.',
      'qualification_max_chars': 'Qualification cannot exceed 30 characters.',
      'qualification_must_contain_letters':
          'Qualification must contain valid letters.',
      'handover_acknowledged_success': 'Handover acknowledged successfully',
      'error_acknowledging_handover': 'Error acknowledging handover',
      'patient_marked_waiting': 'marked as Waiting ✓',
      'cancel_appointment': 'Cancel Appointment',
      'cancel_appointment_confirm':
          'Are you sure you want to cancel the appointment for',
      'reason_for_cancellation': 'Reason for Cancellation *',
      'cancel_reason_hint':
          'e.g. Patient requested cancellation due to personal emergency',
      'enter_cancellation_reason': 'Please enter a cancellation reason',
      'reason_min_3_chars': 'Reason must be at least 3 characters',
      'reason_max_200_chars': 'Reason cannot exceed 200 characters',
      'reason_must_contain_letters':
          'Reason must contain alphabetic characters',
      'keep_appointment': 'Keep Appointment',
      'appointment_cancelled_success': 'cancelled ✓',
      'vitals_future_disabled':
          'Vitals collection is disabled for future-dated appointments.',
      'capture_vitals': 'Capture Vitals',
      'blood_pressure_label': 'Blood Pressure (mmHg)',
      'systolic': 'Systolic',
      'diastolic': 'Diastolic',
      'enter_bp_systolic': 'Please enter BP systolic',
      'enter_a_number': 'Enter a number',
      'cannot_be_zero': 'Cannot be 0',
      'bp_systolic_range': 'BP Systolic must be between 90 and 300 mmHg',
      'enter_bp_diastolic': 'Please enter BP diastolic',
      'bp_diastolic_range': 'BP Diastolic must be between 50 and 180 mmHg',
      'sugar_level_label': 'Sugar Level (mg/dL)',
      'enter_sugar_level': 'Please enter sugar level',
      'sugar_range': 'Sugar Level must be between 30 and 600 mg/dL',
      'temperature_label': 'Temperature (°F)',
      'enter_temperature': 'Please enter temperature',
      'temperature_range': 'Temperature must be between 90 and 115 °F',
      'chief_complaint': 'Chief Complaint',
      'chief_complaint_hint': 'Describe symptoms or reason for visit...',
      'save_vitals': 'Save Vitals',
      'vitals_saved_triaged': 'Vitals saved & patient triaged ✓',
      'register_walk_in': 'Register Walk-in Patient',
      'please_select_patient': 'Please select patient',
      'assign_doctor_label': 'Assign Doctor',
      'select_doctor_hint': 'Select doctor...',
      'please_select_doctor': 'Please select doctor',
      'available_time_slots_today': 'Available Time Slots (Today)',
      'no_slots_available_today': 'No slots available for this doctor today.',
      'please_select_time_slot': 'Please select a time slot',
      'patient_intake_vitals': 'Patient Intake Vitals',
      'walk_in_registered_waiting': 'Walk-in registered and added to waiting!',
      'register_and_add_to_queue': 'Register & Add to Queue',

      // Patient Registration Validation Errors
      'please_enter_emergency_contact_name':
          'Please enter Emergency Contact Name',
      'emergency_contact_name_max_chars':
          'Emergency Contact Name cannot exceed 60 characters',
      'please_enter_relation': 'Please enter Relation',
      'relation_max_chars': 'Relation cannot exceed 20 characters',
      'please_enter_emergency_mobile': 'Please enter Emergency Mobile Number',
      'emergency_mobile_start_digit':
          'Emergency mobile number must start with 6, 7, 8, or 9',
      'emergency_mobile_exact_10_digits':
          'Emergency mobile number must be exactly 10 digits',
      'please_enter_address_1': 'Please enter Address Line 1',
      'address_1_invalid_chars':
          'Address Line 1 contains invalid special characters',
      'address_1_max_chars': 'Address Line 1 cannot exceed 150 characters',
      'address_2_invalid_chars':
          'Address Line 2 contains invalid special characters',
      'address_2_max_chars': 'Address Line 2 cannot exceed 120 characters',
      'please_select_district': 'Please select a valid District',
      'please_enter_pincode': 'Please enter Pincode',
      'pincode_exact_6_digits': 'Pincode must be exactly 6 digits',
      'pincode_valid_tamilnadu_6':
          'Please enter a valid Tamil Nadu Pincode (starts with 6)',
      'pincode_valid_tamilnadu_60_64':
          'Please enter a valid Tamil Nadu Pincode (starts with 60-64)',
      'height_valid_number': 'Height must be a valid number',
      'height_greater_than_0': 'Height must be greater than 0',
      'height_between_30_300': 'Height must be between 30 and 300 cm',
      'weight_valid_number': 'Weight must be a valid number',
      'weight_greater_than_0': 'Weight must be greater than 0',
      'weight_between_05_500': 'Weight must be between 0.5 and 500 kg',
      'systolic_integer': 'Systolic BP must be an integer',
      'systolic_cannot_be_zero': 'Systolic BP cannot be 0',
      'diastolic_integer': 'Diastolic BP must be an integer',
      'diastolic_cannot_be_zero': 'Diastolic BP cannot be 0',
      'sugar_number': 'Sugar Level must be a number',
      'sugar_cannot_be_zero': 'Sugar Level cannot be 0',
      'temp_number': 'Temperature must be a number',
      'temp_cannot_be_zero': 'Temperature cannot be 0',
      'please_select_blood_group': 'Please select a valid Blood Group',
      'must_contain_alphabetic': 'Must contain alphabetic characters',
      'contains_invalid_special_chars': 'Contains invalid special characters',
      'only_letters_spaces_hyphens':
          'Only letters, spaces, and hyphens (-) are allowed',
      'please_select_smoking_status':
          'Please select a valid smoking status from the list',
      'please_select_alcohol_status':
          'Please select a valid alcohol status from the list',

      // Patient Insights
      'interview_for': 'Interview for',
      'save_insights': 'Save Insights',
      'loading_patient_insights': 'Loading patient insights...',
      'questions_to_ask': 'questions to ask',
      'answer_label': 'ANSWER',
      'patient_response_hint': 'Type patient\'s response here...',
      'data_captured': 'DATA CAPTURED',
      'why_we_ask': 'WHY WE ASK',
      'max_length_250': 'Maximum length is 250 characters',
      'insights_correct_invalid':
          'Please correct invalid entries before saving.',
      'insights_must_contain_alpha':
          'All answered questions must contain alphabetic characters.',
      'insights_invalid_chars': 'Answers contain invalid special characters.',
      'insights_max_length': 'Answers must not exceed 250 characters.',
      'insights_answer_at_least_one':
          'Please answer at least one question before saving.',
      'insights_saved_success': 'Patient insights saved successfully!',
      'insights_save_error': 'Error saving insights:',

      // Patient Form Placeholders
      'enter_height_cm': 'Enter Height (cm)',
      'enter_weight_kg': 'Enter Weight (kg)',
      'enter_systolic_hint': 'Enter Systolic',
      'enter_diastolic_hint': 'Enter Diastolic',
      'enter_sugar_level_hint': 'Enter Sugar Level',
      'enter_temperature_hint': 'Enter Temperature',
      'enter_allergies': 'Enter Allergies',
      'enter_pre_existing_conditions': 'Enter Pre-existing Conditions',
      'describe_health_complaints_hint':
          'Describe current health complaints...',
      'previous_medical_history_hint':
          'Previous conditions, surgeries, medications...',
      'enter_occupation': 'Enter occupation',
      'enter_physical_activities': 'Enter Physical Activities',
      'dietary_preferences_hint': 'Dietary preferences and eating patterns...',
      'select_status': 'Select status',
      'select_frequency': 'Select frequency',
      'describe_daily_physical_activities_hint':
          'Describe daily physical activities...',
      'dob_hint': 'dd/mm/yyyy',

      // Pagination & Active Visit Modal
      'rows_per_page': 'Rows per page:',
      'rows': 'Rows:',
      'showing': 'Showing',
      'page': 'Page',
      'of': 'of',
      'entries': 'entries',
      'visits': 'visits',
      'active_visit_in_progress': 'Active Visit In-Progress',
      'active_visit_desc':
          'You currently have an active home visit in progress. Nurses cannot execute multiple active visits simultaneously.',
      'visit_number': 'Visit Number',
      'started_at': 'Started At',
      'active_visit_note':
          'Please complete or resume your ongoing visit before starting another session.',
      'dismiss': 'Dismiss',
      'resume_active_visit': 'Resume Active Visit',
      'exit_to_visits_list': 'Exit to Visits List',
    },
    'ta': {
      // Navigation
      'dashboard': 'முகப்பு',
      'patients': 'நோயாளிகள்',
      'appointments': 'முன்பதிவுகள்',
      'doctors': 'மருத்துவர்கள்',
      'admission_counter': 'சேர்க்கை பிரிவு',
      'billing': 'கட்டணம் & ரசீதுகள்',
      'pharmacy': 'மருந்தகம்',
      'laboratory': 'ஆய்வகம்',
      'opd_management': 'வெளிநோயாளி பிரிவு',
      'ipd_management': 'உள்நோயாளி பிரிவு',
      'icu_management': 'தீவிர சிகிச்சை பிரிவு',
      'ot_management': 'அறுவை சிகிச்சை அரங்கம்',
      'inventory': 'இருப்பு மேலாண்மை',
      'pending_tests': 'நிலுவை சோதனைகள்',
      'completed_tests': 'முடிந்த சோதனைகள்',
      'resources': 'வளங்கள்',
      'prescriptions': 'மருந்துச் சீட்டுகள்',
      'medicines': 'மருந்துகள்',
      'dispense': 'மருந்து வழங்குதல்',
      'reports': 'அறிக்கைகள்',
      'staff': 'பணியாளர்கள் மேலாண்மை',
      'settings': 'அமைப்புகள்',
      'profile': 'சுயவிவரம்',
      'logout': 'வெளியேறு',
      'access_control': 'அணுகல் கட்டுப்பாடு (RBAC)',
      'shift_allocation': 'பணி முறை ஒதுக்கீடு',
      'icu_emergency': 'தீவிர சிகிச்சை பிரிவு (ICU)',
      'master_catalog': 'முதன்மை அட்டவணை',
      'medicine_catalog': 'மருந்துகள் அட்டவணை',
      'medication_catalog_title': 'மருந்துகள் அட்டவணை',
      'medication_catalog_desc': 'மருத்துவமனை மருந்துகள் மற்றும் பயன்பாட்டுப் பொருட்களை நிர்வகிக்கவும்',
      'search_by_medicine_name': 'மருந்தின் பெயர் மூலம் தேடவும்',
      'add_medication': 'மருந்து சேர்',
      'add_new_medication': 'புதிய மருந்து சேர்க்க',
      'med_category': 'பிரிவு / வகை',
      'med_default_unit': 'இயல்புநிலை அலகு',
      'med_initial_stock': 'ஆரம்ப இருப்பு அளவு',
      'med_low_stock_alert': 'குறைந்த இருப்பு எச்சரிக்கை அளவு',
      'med_controlled_substance': 'கட்டுப்படுத்தப்பட்ட மருந்து (Controlled)',
      'med_controlled_desc': 'சிறப்பு மருந்துச் சீட்டு மற்றும் பதிவு தேவைப்படுகிறது',
      'med_total': 'மொத்தம்',
      'med_in_stock': 'இருப்பில் உள்ளது',
      'med_out_of_stock': 'இருப்பு இல்லை',
      'med_surgical_item': 'அறுவை சிகிச்சை பொருட்கள்',
      'med_icu_consumable': 'தீவிர சிகிச்சை பொருட்கள்',
      'med_unit': 'அலகு',
      'med_stock_avail': 'இருப்பு நிலை',
      'med_actions': 'செயல்கள்',
      'med_remove_title': 'மருந்தை நீக்கு',
      'med_remove_confirm': 'நீங்கள் நிச்சயமாக நீக்க விரும்புகிறீர்களா: ',
      'med_remove_suffix': 'மருந்து பட்டியலிலிருந்து நீக்கப்படும்? இதை மாற்ற முடியாது.',
      'med_no_match': 'பொருந்தும் மருந்துகள் எதுவும் இல்லை',
      'med_empty': 'மருந்து பட்டியலில் இன்னும் மருந்துகள் இல்லை',
      'med_click_add': 'புதிய மருந்தைச் சேர்க்க "மருந்து சேர்" என்பதைக் கிளிக் செய்யவும்',
      'home_visit_consumables': 'வீட்டுப் பராமரிப்பு பொருட்கள்',
      'carried_kit_items': 'எடுத்துச்செல்லும் பொருட்கள்',
      'ipd_beds': 'IPD படுக்கைகள்',
      'ipd_bed_catalog': 'IPD படுக்கைகள் அட்டவணை',
      'manage_ipd_beds_subtitle': 'வார்டு படுக்கைகள், ஆக்கிரமிப்பு மற்றும் நிலையை நிர்வகிக்கவும்',
      'add_bed': 'படுக்கை சேர்',
      'add_new_bed': 'புதிய IPD படுக்கை சேர்க்க',
      'edit_bed': 'படுக்கை திருத்து',
      'delete_bed': 'படுக்கை நீக்கு',
      'welcome_back': 'மீண்டும் வருக,',
      'system_admin': 'கணினி நிர்வாகி',
      'hospital_overview_sub': 'இன்று உங்கள் மருத்துவமனையில் நடப்பவை இதோ.',
      'total_staff': 'மொத்த பணியாளர்கள்',
      'active_home_visits': 'செயலில் உள்ள வீட்டுப் பராமரிப்பு',
      'active_scheduled': 'செயலில் / திட்டமிடப்பட்டது',
      'view_details': 'விவரங்களை காண்க',
      'admin_actions': 'நிர்வாக செயல்கள்',
      'register_new_staff': 'புதிய பணியாளர்\nபதிவு செய்',
      'register_new_patient': 'புதிய நோயாளி\nபதிவு செய்',
      'system_alerts': 'கணினி எச்சரிக்கைகள்',
      'staff_roster': 'பணியாளர்கள் பணிப் பட்டியல்',
      'staff_roster_sub': 'தினசரி திட்டமிடப்பட்ட பணி இருப்பு (திங்கள் - ஞாயிறு)',
      'today_on_duty': 'இன்று: {count} பணியில்',
      'under_maintenance': 'பராமரிப்பில் உள்ளது',
      'cleaning_sanitizing': 'சுத்தம் செய்யப்படுகிறது',
      'ready_for_admission': 'கிடைக்கிறது (சேர்க்கைக்கு தயார்)',
      'bed_number': 'படுக்கை எண்',
      'ward_category': 'வார்டு வகை',
      'occupant': 'நோயாளி',
      'no_beds_found': 'படுக்கைகள் எதுவும் கிடைக்கவில்லை',

      // Actions & General Buttons
      'save': 'சேமி',
      'cancel': 'ரத்து செய்',
      'close': 'வெளியேறு',
      'submit': 'சமர்ப்பி',
      'edit': 'திருத்து',
      'delete': 'நீக்கு',
      'search': 'தேடுக',
      'search_anything': 'தேடவும்...',
      'filter': 'வடிகட்டு',
      'refresh': 'புதுப்பி',
      'book_appointment': 'முன்பதிவு செய்க',
      'new_patient': 'புதிய நோயாளி',
      'new_patient_registration': 'புதிய நோயாளி பதிவு',
      'register_patient': 'நோயாளி பதிவு செய்',
      'help': 'உதவி',
      'share': 'பகிர்',
      'back': 'பின்னே',
      'notifications': 'அறிவிப்புகள்',
      'view': 'காண்க',
      'actions': 'செயல்கள்',
      'print': 'அச்சிடு',
      'download': 'பதிவிறக்கு',
      'export': 'ஏற்றுமதி',
      'clear': 'அழி',
      'apply': 'பயன்படுத்து',
      'reset': 'மீட்டமை',
      'confirm': 'உறுதிப்படுத்து',
      'proceed': 'தொடரவும்',
      'select': 'தேர்ந்தெடு',
      'loading': 'ஏற்றுகிறது...',
      'no_data': 'தகவல் எதுவும் இல்லை',
      'all': 'அனைத்தும்',
      'date': 'தேதி',
      'time': 'நேரம்',
      'notes': 'குறிப்புகள்',

      // Theme & Settings
      'app_settings': 'பயன்பாட்டு அமைப்புகள்',
      'language': 'மொழி',
      'select_language': 'மொழியைத் தேர்ந்தெடுக்கவும்',
      'english': 'English (ஆங்கிலம்)',
      'tamil': 'தமிழ் (Tamil)',
      'theme': 'தீம் பயன்முறை',
      'light_mode': 'வெளிச்சம்',
      'dark_mode': 'இருள்',
      'system_default': 'கணினி இயல்பு',
      'language_subtitle': 'பயன்பாட்டின் மொழியைத் தேர்ந்தெடுக்கவும்',
      'theme_subtitle': 'உங்கள் விருப்பத்திற்கேற்ப தோற்றத்தை மாற்றவும்',
      'theme_mode_applied': 'தீம் வெற்றிகரமாக மாற்றப்பட்டது',
      'language_applied': 'மொழி வெற்றிகரமாக மாற்றப்பட்டது',

      // Information & Roles
      'status': 'நிலை',
      'active': 'செயலில்',
      'inactive': 'செயலற்றது',
      'today': 'இன்று',
      'welcome': 'வரவேற்கிறோம்',
      'total_patients': 'மொத்த நோயாளிகள்',
      'upcoming_appointments': 'வரவிருக்கும் முன்பதிவுகள்',
      'recent_patients': 'சமீபத்திய நோயாளிகள்',
      'staff_id': 'பணியாளர் எண்',
      'email_address': 'மின்னஞ்சல் முகவரி',
      'mobile_number': 'அலைபேசி எண்',
      'onboarded_date': 'சேர்ந்த தேதி',
      'role': 'பதவி',
      'admin': 'நிர்வாகி',
      'super_admin': 'தலைமை நிர்வாகி',
      'doctor': 'மருத்துவர்',
      'nurse': 'செவிலியர்',
      'front_desk': 'வரவேற்பாளர்',
      'lab_technician': 'ஆய்வக வல்லுநர்',
      'pharmacist': 'மருந்தாளர்',
      'anaesthetist': 'மயக்க மருந்து நிபுணர்',
      'confirm_logout': 'வெளியேறுவதை உறுதிப்படுத்தவும்',
      'are_you_sure_logout': 'நீங்கள் நிச்சயமாக வெளியேற விரும்புகிறீர்களா?',
      'yes': 'ஆம்',

      // Login Screen
      'sign_in_dashboard': 'உங்கள் முகப்பை அணுக உள்நுழையவும்',
      'enter_email_address': 'மின்னஞ்சல் முகவரியை உள்ளிடவும்',
      'password': 'கடவுச்சொல்',
      'enter_password': 'கடவுச்சொல்லை உள்ளிடவும்',
      'forgot_password': 'கடவுச்சொல் மறந்துவிட்டதா?',
      'sign_in': 'உள்நுழைக',
      'please_enter_email': 'மின்னஞ்சல் முகவரியை உள்ளிடவும்',
      'valid_email': 'சரியான மின்னஞ்சல் முகவரியை உள்ளிடவும்',
      'please_enter_password': 'கடவுச்சொல்லை உள்ளிடவும்',
      'password_min_length':
          'கடவுச்சொல் குறைந்தபட்சம் 8 எழுத்துக்கள் இருக்க வேண்டும்',
      'hospital_title': 'ஸ்ரீ பொன்னி\nமருத்துவ முகப்பு',
      'hospital_subtitle':
          'அங்கீகரிக்கப்பட்ட மருத்துவம் மற்றும் நிர்வாகப் பணியாளர்களுக்கான பாதுகாப்பான தளம்.',

      // Patient Management
      'patient_records': 'நோயாளிகள்',
      'manage_patient_records':
          'நோயாளி பதிவுகள் மற்றும் தகவல்களை நிர்வகிக்கவும்',
      'search_patients_hint': 'பெயர், எண் அல்லது அலைபேசி மூலம் தேடவும்...',
      'uhid': 'நோயாளி எண் (UHID)',
      'patient_name': 'நோயாளி பெயர்',
      'age_gender': 'வயது / பாலினம்',
      'last_visit': 'கடைசி வருகை',
      'all_ages': 'அனைத்து வயது',
      'all_genders': 'அனைத்து பாலினம்',
      'all_status': 'அனைத்து நிலை',
      'male': 'ஆண்',
      'female': 'பெண்',
      'other': 'மற்றவை',
      'age_range': 'வயது வரம்பு',
      'date_range': 'தேதி வரம்பு',
      'under_18': '18 வயதுக்கு கீழ்',
      '18-35': '18-35 வயது',
      '36-60': '36-60 வயது',
      'over_60': '60 வயதுக்கு மேல்',
      'any_time': 'எந்த நேரமும்',
      'last_7_days': 'கடந்த 7 நாட்கள்',
      'last_30_days': 'கடந்த 30 நாட்கள்',
      'this_year': 'இந்த ஆண்டு',
      'no_patients_found': 'நோயாளிகள் எவரும் காணப்படவில்லை',

      // Appointments
      'appointment_management': 'முன்பதிவுகள்',
      'manage_appointments_subtitle':
          'மருத்துவர் ஆலோசனைகளை கண்காணித்து நிர்வகிக்கவும்',
      'upcoming': 'வரவிருக்கும்',
      'completed': 'முடிந்தவை',
      'cancelled': 'ரத்து செய்யப்பட்டவை',
      'search_appointments_hint':
          'நோயாளி, மருத்துவர் அல்லது UHID மூலம் தேடுக...',
      'date_time': 'தேதி & நேரம்',
      'slot': 'நேர இடைவெளி',
      'select_doctor': 'மருத்துவரைத் தேர்ந்தெடுக்கவும்',
      'select_patient': 'நோயாளியைத் தேர்ந்தெடுக்கவும்',
      'select_date': 'தேதியைத் தேர்ந்தெடுக்கவும்',
      'no_appointments_found': 'முன்பதிவுகள் எதுவும் இல்லை',
      'reschedule': 'நேரம் மாற்று',
      'department': 'துறை',
      'type': 'வகை',
      'reason': 'காரணம்',
      'search_appointments': 'நோயாளி, மருத்துவர் அல்லது துறை மூலம் தேடுக...',

      // Doctors
      'doctor_directory': 'மருத்துவர்கள்',
      'doctor_directory_subtitle':
          'மருத்துவமனை மருத்துவர்கள் மற்றும் நிபுணர்களைக் காண்க',
      'search_doctors_hint': 'பெயர், எண் அல்லது சிறப்புத் துறை மூலம் தேடுக...',
      'all_doctors': 'அனைத்து மருத்துவர்கள்',
      'available_today': 'இன்று கிடைக்கும் மருத்துவர்கள்',
      'on_leave': 'விடுப்பில்',
      'specialization': 'சிறப்புத் துறை',
      'experience': 'அனுபவம்',
      'consultation_fee': 'ஆலோசனைக் கட்டணம்',

      // Billing & Invoices
      'billing_invoices': 'கட்டணம் & ரசீதுகள்',
      'manage_billing_subtitle':
          'கட்டணங்கள், ரசீதுகள் மற்றும் சேவைகளை நிர்வகிக்கவும்',
      'quick_billing': 'விரைவு கட்டணம்',
      'invoices': 'ரசீதுகள்',
      'generate_invoice': 'ரசீது உருவாக்கு',
      'invoice_no': 'ரசீது எண்',
      'amount': 'தொகை',
      'payment_method': 'பணம் செலுத்தும் முறை',
      'paid': 'செலுத்தப்பட்டது',
      'pending': 'நிலுவையில்',
      'cash': 'ரொக்கம்',
      'card': 'அட்டை (Card)',
      'upi': 'UPI / இணைய வழி',
      'subtotal': 'கூட்டுத் தொகை',
      'tax': 'வரி',
      'discount': 'தள்ளுபடி',
      'grand_total': 'மொத்தத் தொகை',
      'print_receipt': 'ரசீது அச்சிடு',

      // Pharmacy & Medicines
      'pharmacy_management': 'மருந்தக மேலாண்மை',
      'manage_pharmacy_subtitle':
          'மருந்துச் சீட்டுகள், மருந்துகள் இருப்பு மற்றும் வழங்கல்',
      'dispense_medicine': 'மருந்து வழங்கு',
      'medicine_name': 'மருந்தின் பெயர்',
      'dosage': 'அளவு',
      'quantity': 'எண்ணிக்கை',
      'in_stock': 'இருப்பில் உள்ளது',
      'out_of_stock': 'இருப்பில் இல்லை',
      'low_stock': 'குறைந்த இருப்பு',

      // Clinical Queues (OPD / IPD / ICU / OT)
      'outpatient_queue': 'வெளிநோயாளி வரிசை',
      'inpatient_queue': 'உள்நோயாளிகள்',
      'bed_number': 'படுக்கை எண்',
      'ward': 'வார்டு',
      'vitals': 'முக்கிய அறிகுறிகள்',
      'blood_pressure': 'இரத்த அழுத்தம்',
      'pulse': 'நாடித் துடிப்பு',
      'temperature': 'உடல் வெப்பநிலை',
      'spo2': 'இரத்த ஆக்ஸிஜன் (SpO2)',
      'height': 'உயரம்',
      'weight': 'எடை',
      'admit_patient': 'சேர்க்கை செய்க',
      'discharge': 'வெளியேற்றுதல்',

      // Dashboards & Stat Cards
      'active_patients': 'செயலில் உள்ள நோயாளிகள்',
      'today_revenue': 'இன்றைய வருவாய்',
      'active_doctors': 'செயலில் உள்ள மருத்துவர்கள்',
      'quick_actions': 'விரைவு செயல்கள்',
      'recent_activity': 'சமீபத்திய நிகழ்வுகள்',
      'system_overview': 'அமைப்பின் கண்ணோட்டம்',
      'pending_vitals': 'நிலுவை முக்கிய அறிகுறிகள்',
      'critical_alerts': 'முக்கிய எச்சரிக்கைகள்',
      'hello': 'வணக்கம்',
      'welcome_hospital_overview':
          'மீண்டும் வருக! உங்கள் மருத்துவமனை கண்ணோட்டம்',
      'active_shift': 'செயலில் உள்ள ஷிப்ட்',
      'active_shift_ipd_notice': 'செயலில் உள்ள ஷிப்ட் அட்டவணை மற்றும் வார்டு ஒதுக்கீடுகள் IPD-க்கு மட்டுமே பொருந்தும்.',
      'alert_active_shift_assigned_ipd': 'செயலில் உள்ள ஷிப்ட்: வார்டில் ஒதுக்கப்பட்டுள்ளது (IPD-க்கு மட்டுமே பொருந்தும்)',
      'alert_no_active_shift_ipd': 'செயலில் உள்ள ஷிப்ட்: இன்று எந்த ஷிப்டும் ஒதுக்கப்படவில்லை (IPD-க்கு மட்டுமே பொருந்தும்)',
      'general_ward': 'பொது வார்டு',
      'assigned_nurse': 'நியமிக்கப்பட்ட செவிலியர்',
      'not_assigned': 'நியமிக்கப்படவில்லை',
      'status_assigned': 'நியமிக்கப்பட்டது',
      'prev_nurse': 'முந்தைய செவிலியர்',
      'next_nurse': 'அடுத்த செவிலியர்',
      'ward_room': 'வார்டு/அறை',
      'none': 'எதுவுமில்லை',
      'view_all': 'அனைத்தையும் காண்க',
      'view_all_alerts': 'அனைத்து எச்சரிக்கைகளையும் காண்க',
      'no_appointments_today': 'இன்று முன்பதிவுகள் ஏதுமில்லை',
      'registered': 'பதிவு செய்யப்பட்டது',
      'quick': 'விரைவு',
      'standard': 'நிலையானது',
      'today_appointments': 'இன்றைய முன்பதிவுகள்',
      'active_admissions': 'உள்நோயாளிகள் சேர்க்கை',
      'patient_visits': 'நோயாளி வருகைகள்',
      'on_duty_doctors': 'பணியிலுள்ள மருத்துவர்கள்',
      'today_home_visits': 'இன்றைய வீட்டுப் பராமரிப்புகள்',
      'hospital_doctor_view': 'மருத்துவமனை மற்றும் மருத்துவர் பார்வை',
      'pending_shift_handover': 'ஷிப்ட் ஒப்படைப்பு நிலுவையில் உள்ளது',
      'incoming_shift_handover_desc': '{nurse}-டமிருந்து {ward} வார்டுக்கான ({shift} ஷிப்ட்) பணி ஒப்படைப்பு வந்துள்ளது. தயவுசெய்து உறுதிப்படுத்தவும்.',
      'acknowledge': 'ஏற்றுக்கொள்',
      'alert_opd_inflow': 'OPD-யில் நோயாளிகளின் அதிக வருகை',
      'alert_ward_capacity': 'வார்டு A முழுமை நிலையை எட்டுகிறது',
      'years_short': 'ஆ',
      'gender_male': 'ஆண்',
      'gender_female': 'பெண்',
      'leave_page': 'வெளியேறு',
      'stay_on_page': 'தொடர்க',
      'unsaved_clinical_data': 'சேமிக்கப்படாத மருத்துவ அமர்வு தரவு',
      'unsaved_patient_reg': 'சேமிக்கப்படாத நோயாளி பதிவு',
      'active_home_visit_body':
          'ஒரு வீட்டுப் பராமரிப்பு அமர்வு தற்போது நடைபெற்றுக்கொண்டிருக்கிறது. இப்போது வெளியேறினால், சேமிக்கப்படாத உள்ளீடுகள் இழக்கப்படும்.\n\nவருகையை விட்டு வெளியேற விரும்புகிறீர்களா?',
      'leave_registration_body':
          'நீங்கள் தற்போது நோயாளி பதிவு படிவத்தை நிரப்பிக்கொண்டிருக்கிறீர்கள். வெளியேறினால் சேமிக்கப்படாத தரவு இழக்கப்படும்.\n\nவெளியேற விரும்புகிறீர்களா?',
      'edit_patient': 'நோயாளியைத் திருத்து',
      'complete_profile': 'சுயவிவரத்தை முடி',
      'book_appointment_desktop': 'சந்திப்பை முன்பதிவு செய்',
      'patient_insights': 'நோயாளி நுண்ணறிவு',
      'patient_id_label': 'நோயாளி ID',
      'onboarded': 'சேர்க்கப்பட்டது',
      'blood_group_label': 'இரத்த வகை',
      'smoker_tag': 'புகைபிடிப்பவர்',
      'alcohol_tag': 'மது',
      'diabetic_tag': 'நீரிழிவு',
      'active_complaints_tag': 'செயலில் உள்ள புகார்கள்',
      'general_patient_tag': 'பொது நோயாளி',
      'gender_other': 'மற்றவை',
      'quick_patient_registration': 'விரைவு நோயாளி பதிவு',
      'fast_checkin_minimal_details': 'குறைந்தபட்ச விவரங்களுடன் விரைவான பதிவு',
      'reason_for_visit_optional': 'வருகைக்கான காரணம் (விருப்பத்தேர்வு)',
      'reason_for_visit_hint':
          'அறிகுறிகள் அல்லது காரணத்தின் சுருக்கமான விளக்கம்...',
      'register_btn': 'பதிவு செய்',
      'need_full_registration': 'முழு விவரங்களுடன் பதிவு செய்ய வேண்டுமா?',
      'please_enter_full_name': 'முழு பெயரை உள்ளிடவும்',
      'name_min_chars': 'பெயர் குறைந்தது 3 எழுத்துகள் இருக்க வேண்டும்',
      'name_max_chars': 'முழு பெயர் 60 எழுத்துகளுக்கு மிகாமல் இருக்க வேண்டும்',
      'email_max_chars':
          'மின்னஞ்சல் முகவரி 100 எழுத்துகளுக்கு மிகாமல் இருக்க வேண்டும்',
      'please_enter_dob': 'பிறந்த தேதியை உள்ளிடவும்',
      'please_enter_mobile': 'அலைபேசி எண்ணை உள்ளிடவும்',
      'mobile_start_digit': 'அலைபேசி எண் 6, 7, 8 அல்லது 9 இல் தொடங்க வேண்டும்',
      'mobile_exact_10_digits':
          'அலைபேசி எண் சரியாக 10 இலக்கங்களாக இருக்க வேண்டும்',
      'please_enter_valid_mobile': 'சரியான அலைபேசி எண்ணை உள்ளிடவும்',
      'please_select_gender': 'பாலினத்தைத் தேர்ந்தெடுக்கவும்',
      'reason_max_chars':
          'வருகைக்கான காரணம் 100 எழுத்துகளுக்கு மிகாமல் இருக்க வேண்டும்',
      'reason_must_contain_alpha':
          'வருகைக்கான காரணம் எழுத்துகளைக் கொண்டிருக்க வேண்டும்',
      'patient_registered_success': 'நோயாளி வெற்றிகரமாக பதிவு செய்யப்பட்டார்!',
      'phone_already_registered':
          'இந்த அலைபேசி எண் ஏற்கனவே பதிவு செய்யப்பட்டுள்ளது:',
      'discard_unsaved_changes': 'சேமிக்கப்படாத மாற்றங்களை நிராகரிக்கவா?',
      'discard_unsaved_body':
          'சேமிக்கப்படாத படிவ உள்ளீடுகள் உள்ளன. மாற்றங்களை நிராகரித்துவிட்டு திரும்பிச் செல்ல விரும்புகிறீர்களா?',
      'stay_on_form': 'தொடர்க',
      'discard_and_leave': 'நிராகரித்து வெளியேறு',

      // Patient Registration & Clinical Workflow
      'complete': 'முடிக்கவும்',
      'home_visit_care': 'வீட்டுப் பராமரிப்பு சேவை',
      'home_visit_care_services': 'வீட்டுப் பராமரிப்பு சேவைகள்',
      'home_visit_care_scheduling': 'வீட்டுப் பராமரிப்பு மற்றும் திட்டமிடல்',
      'home_visit_care_scheduling_sub':
          'செவிலியர்கள் மற்றும் நோயாளிகளை ஒதுக்குவதன் மூலம் வீட்டுப் பராமரிப்பைத் திட்டமிடுங்கள்',
      'home_visit_care_title': 'வீட்டுப் பராமரிப்பு சேவைகள்',
      'home_visit_care_sub':
          'நோயாளியின் வீட்டு பராமரிப்பு & பில்லிங் நிர்வகிக்கவும்',
      'schedule_home_visit': 'வீட்டுப் பராமரிப்பை திட்டமிடு',
      'manage_home_visit_desc':
          'நோயாளியின் வீட்டு பராமரிப்பு, முக்கிய அளவீடுகள், டிரஸ்ஸிங் மற்றும் பில்லிங் நிர்வகிக்கவும்',
      'home_visit_timeline': 'வீட்டுப் பராமரிப்பு காலவரிசை',
      'no_home_visit_records': 'வீட்டுப் பராமரிப்பு பதிவுகள் எதுவும் இல்லை',
      'no_home_visit_desc':
          'இந்த நோயாளிக்கு வீட்டுப் பராமரிப்பு பதிவுகள் எதுவும் இல்லை.',
      'total_visits': 'மொத்த வருகைகள்',
      'scheduled': 'திட்டமிட்டவை',
      'scheduled_status': 'திட்டமிடப்பட்டது',
      'status_scheduled': 'திட்டமிடப்பட்டது',
      'in_progress': 'செயலில்',
      'completed_status': 'நிறைவு',
      'total': 'மொத்தம்',
      'all_dates': 'அனைத்து தேதிகள்',
      'tomorrow': 'நாளை',
      'pick_date': 'தேதியைத் தேர்ந்தெடு',
      'search_patient_hint': 'நோயாளி, நோயாளி ஐடி, வருகை # தேடவும்...',
      'search_patient_admin_hint':
          'நோயாளி, நோயாளி ஐடி, செவிலியர், வருகை # தேடவும்...',
      'no_home_visits_found':
          'தேடலுக்குப் பொருந்தக்கூடிய வீட்டுப் பராமரிப்பு வருகைகள் எதுவும் கிடைக்கவில்லை.',
      'view_summary': 'சுருக்கம்',
      'execute_visit': 'செயல்படுத்து',
      'resume_visit': 'தொடர்க',
      'stop_care_plan': 'பராமரிப்புத் திட்டத்தை நிறுத்து',
      'nurse_label_prefix': 'செவிலியர்:',
      'nurse_colon': 'செவிலியர்: ',
      'attender_verification_done': 'பராமரிப்பாளர் சரிபார்ப்பு நிறைவுற்றது: {date}',
      'patient_label': 'நோயாளி:',
      'edit_entry': 'பதிவைத் திருத்து',
      'delete_entry': 'பதிவை நீக்கு',
      'save_schedule_config': 'அட்டவணை அமைப்பை சேமி',
      'vitals_schedule_updated': 'உயிரளவுகள் அட்டவணை அமைப்பு வெற்றிகரமாக புதுப்பிக்கப்பட்டது!',
      'home_visit_details': 'வீட்டுப் பராமரிப்பு விவரங்கள்',
      'visit_not_found': 'வருகை காணப்படவில்லை அல்லது ஏற்றுவதில் தோல்வி.',
      'tab_kit_devices': 'கிட் & உபகரணங்கள்',
      'tab_vitals': 'முக்கிய அளவீடுகள்',
      'tab_nursing_care': 'செவிலியர் பராமரிப்பு',
      'tab_meds_consumables': 'மருந்துகள் & பொருட்கள்',
      'tab_photo_evidence': 'புகைப்பட ஆதாரம்',
      'tab_live_summary': 'நேரடி சுருக்கம்',
      'select_add_kit_header':
          'பயன்படுத்திய கிட் பொருட்கள் மற்றும் மருத்துவ உபகரணங்களைத் தேர்ந்தெடுக்கவும்',
      'select_add_kit_sub':
          'இந்த வருகையின் போது பயன்படுத்தப்பட்ட கிட் பொருட்கள் அல்லது மருத்துவ உபகரணங்களைச் சேர்க்கவும்.',
      'add_kit_box_header':
          'வருகையின் போது பயன்படுத்திய கிட் கருவி / பொருளைச் சேர்க்கவும்',
      'kit_device_item': 'கிட் / கருவி உருப்படி',
      'select_kit_item_hint': 'கிட் பொருள் / கருவியைத் தேர்ந்தெடுக்கவும்',
      'category': 'வகை',
      'add_kit_item': 'கிட் பொருளைச் சேர்',
      'adding': 'சேர்க்கிறது...',
      'carried_used_kit_list':
          'கொண்டுவரப்பட்ட மற்றும் பயன்படுத்தப்பட்ட கிட் கருவிகளின் பட்டியல்',
      'items': 'உருப்படிகள்',
      'qty': 'அளவு',
      'unsaved_form_data': 'சேமிக்கப்படாத படிவத் தரவு',
      'unsaved_form_leave_confirm':
          'இந்தப் பக்கத்தை விட்டு வெளியேற விரும்புகிறீர்களா? சேமிக்கப்படாத படிவத் தரவு அல்லது உள்ளீடுகள் இழக்கப்படும்.',
      'stop_discontinue_care': 'பராமரிப்பை நிறுத்து',
      'stop_care_short': 'பராமரிப்பை நிறுத்து',
      'visit_num_label': 'வருகை #:',
      'date_label': 'தேதி:',
      'back_to_patients': 'நோயாளிகள் பட்டியலுக்குத் திரும்பு',
      'complete_patient_profile': 'நோயாளி சுயவிவரத்தை முடிக்கவும்',
      'edit_patient_profile': 'நோயாளி சுயவிவரத்தைத் திருத்து',
      'fill_patient_info_history':
          'நோயாளி தகவல் மற்றும் மருத்துவ வரலாற்றை நிரப்பவும்',
      'update_patient_info_history':
          'நோயாளி தகவல் மற்றும் மருத்துவ வரலாற்றைப் புதுப்பிக்கவும்',
      'basic_details': 'அடிப்படை விவரங்கள்',
      'medical_intake': 'மருத்துவ விவரங்கள்',
      'lifestyle_data': 'வாழ்க்கை முறை தரவு',
      'review': 'சரிபார்த்தல்',
      'full_name': 'முழு பெயர்',
      'enter_patient_full_name': 'நோயாளியின் முழு பெயரை உள்ளிடவும்',
      'date_of_birth': 'பிறந்த தேதி',
      'gender': 'பாலினம்',
      'select_gender': 'பாலினத்தைத் தேர்ந்தெடுக்கவும்',
      'enter_mobile_number': 'கைப்பேசி எண்ணை உள்ளிடவும்',
      'emergency_contact_name': 'அவசர தொடர்பு பெயர்',
      'enter_name': 'பெயரை உள்ளிடவும்',
      'relation': 'உறவுமுறை',
      'enter_relation': 'உறவுமுறையை உள்ளிடவும்',
      'emergency_mobile_number': 'அவசர தொடர்பு கைப்பேசி எண்',
      'address_line_1': 'முகவரி வரி 1',
      'enter_address_line_1': 'முகவரி வரி 1-ஐ உள்ளிடவும்',
      'address_line_2': 'முகவரி வரி 2',
      'enter_address_line_2': 'முகவரி வரி 2-ஐ உள்ளிடவும்',
      'district': 'மாவட்டம்',
      'select_district': 'மாவட்டத்தைத் தேர்ந்தெடுக்கவும்',
      'pincode': 'அஞ்சல் குறியீடு',
      'enter_pincode': 'அஞ்சல் குறியீட்டை உள்ளிடவும்',
      'next': 'அடுத்து',
      'prev': 'முந்தைய',
      'previous': 'முந்தைய',
      'height_cm': 'உயரம் (செ.மீ)',
      'weight_kg': 'எடை (கிலோ)',
      'bp_systolic': 'இரத்த அழுத்தம் சிஸ்டாலிக் (mmHg)',
      'bp_diastolic': 'இரத்த அழுத்தம் டயஸ்டாலிக் (mmHg)',
      'sugar_level': 'சர்க்கரை அளவு (mg/dL)',
      'temperature_f': 'உடல் வெப்பநிலை (°F)',
      'blood_group': 'இரத்த வகை',
      'select_blood_group': 'இரத்த வகையைத் தேர்ந்தெடுக்கவும்',
      'allergies': 'ஒவ்வாமைகள் (Allergies)',
      'chronic_conditions': 'நீண்டகால நோய்கள் (Chronic Conditions)',
      'reason_for_visit': 'வருகைக்கான காரணம்',
      'past_medical_history': 'முந்தைய மருத்துவ வரலாறு',
      'smoking_status': 'புகைபிடிக்கும் பழக்கம்',
      'alcohol_status': 'மது அருந்தும் பழக்கம்',
      'occupation': 'தொழில்',
      'hobbies': 'பொழுதுபோக்குகள்',
      'food_habits': 'உணவுப் பழக்கம்',
      'physical_activity': 'உடற்பயிற்சி / செயல்பாடு',
      'quick_register': 'விரைவு பதிவு',
      'standard_register': 'வழக்கமான பதிவு',

      // Password Recovery
      'forgot_password_title': 'கடவுச்சொல் மறந்துவிட்டதா?',
      'forgot_password_subtitle':
          'சரிபார்ப்பு OTP குறியீட்டைப் பெற உங்கள் பதிவு செய்யப்பட்ட மின்னஞ்சல் முகவரியை உள்ளிடவும்.',
      'send_otp': 'சரிபார்ப்புக் குறியீட்டை அனுப்பு',
      'enter_otp': 'சரிபார்ப்புக் குறியீட்டை உள்ளிடவும்',
      'resend_otp': 'மீண்டும் குறியீட்டை அனுப்பு',
      'verify_otp': 'சரிபார்த்து தொடரவும்',
      'new_password': 'புதிய கடவுச்சொல்',
      'confirm_password': 'புதிய கடவுச்சொல்லை உறுதிப்படுத்துக',
      'reset_password': 'கடவுச்சொல்லை மீட்டமை',
      'back_to_sign_in': 'மீண்டும் உள்நுழைவுக்குச் செல்',
      'password_reset_success': 'கடவுச்சொல் வெற்றிகரமாக மீட்டமைக்கப்பட்டது!',

      // Nurse Module - Profile & Settings
      'overview_profile_desc':
          'உங்கள் தொழில்முறை விவரங்கள் மற்றும் அமைப்புகளின் கண்ணோட்டம்',
      'edit_profile': 'சுயவிவரத்தைத் திருத்து',
      'save_profile': 'சுயவிவரத்தைச் சேமி',
      'save_changes': 'மாற்றங்களைச் சேமி',
      'professional_details': 'தொழில்முறை விவரங்கள்',
      'qualification': 'கல்வித் தகுதி',
      'nursing_registration_number': 'செவிலியர் பதிவு எண்',
      'years_of_experience': 'அனுபவ ஆண்டுகள்',
      'registration_certificate': 'பதிவுச் சான்றிதழ்',
      'registration_certificate_doc': 'பதிவுச் சான்றிதழ் ஆவணம்',
      'view_certificate': 'சான்றிதழைக் காண்க',
      'choose_file': 'கோப்பைத் தேர்ந்தெடு',
      'no_certificate_uploaded': 'சான்றிதழ் எதுவும் பதிவேற்றப்படவில்லை',
      'no_certificate_yet': 'இதுவரை சான்றிதழ் எதுவும் பதிவேற்றப்படவில்லை',
      'bio_summary': 'சுயவிவரச் சுருக்கம்',
      'bio_summary_hint': 'உங்கள் அனுபவத்தின் சுருக்கத்தைப் பகிரவும்...',
      'profile_summary': 'சுயவிவரச் சுருக்கம்',
      'profile_summary_hint': 'உங்கள் அனுபவத்தின் சுருக்கத்தைப் பகிரவும்...',
      'enter_bio_summary': 'உங்கள் சுயவிவரம்/பணி சுருக்கத்தை உள்ளிடவும்',
      'exit': 'வெளியேறு',
      'exit_action': 'வெளியேறு',
      'head_nurse': 'தலைமைச் செவிலியர்',
      'procedure_charge_breakdown': 'நடைமுறை கட்டண விவரம்:',
      'per_procedure': 'ஒரு நடைமுறைக்கு',
      'total_procedure_charge': 'மொத்த நடைமுறை கட்டணம்',
      'procedure_consumables': 'நடைமுறை உபயோகப் பொருட்கள்',
      'add_manually': 'கைமுறையாகச் சேர்',
      'no_mapped_consumables_hint':
          'இந்த நடைமுறைக்கு முன்பே ஒதுக்கப்பட்ட உபயோகப் பொருட்கள் இல்லை. சேர்க்க மேலே உள்ள "+ கைமுறையாகச் சேர்" என்பதை அழுத்தவும்.',
      'consumable_item': 'உபயோகப் பொருள்',
      'qty_per_proc': 'அளவு / முறை',
      'required_qty': 'தேவையான அளவு',
      'procedure_base_charge': 'நடைமுறை அடிப்படை கட்டணம்:',
      'total_consumables_cost': 'மொத்த உபயோகப் பொருட்கள் செலவு:',
      'grand_total_price': 'மொத்த இறுதி விலை:',
      'add_consumable_item': 'உபயோகப் பொருள் சேர்',
      'add_consumable': 'உபயோகப் பொருளைச் சேர்',
      'consumable_name': 'உபயோகப் பொருள் பெயர்',
      'select_or_type_consumable_hint':
          'உபயோகப் பொருளைத் தேர்ந்தெடுக்கவும் அல்லது உள்ளிடவும்',
      'please_enter_consumable_name':
          'தயவுசெய்து உபயோகப் பொருள் பெயரைத் தேர்ந்தெடுக்கவும் அல்லது உள்ளிடவும்',
      'locked_by_catalog': 'பட்டியலில் பூட்டப்பட்டது',
      'price_max_50000': 'விலை (அதிகபட்சம் ₹50,000)',
      'price_locked_catalog_tooltip':
          'பட்டியலில் உள்ள பொருட்களுக்கு விலை மாற்ற முடியாது',
      'charge_per_proc_hint': 'ஒரு நடைமுறைக்கான கட்டணம் (அதிகபட்சம் ₹1,00,000)',
      'pc': 'எண்ணிக்கை (Pc)',
      'pair': 'ஜோடி (Pair)',
      'box': 'பெட்டி (Box)',
      'roll': 'ரோல் (Roll)',
      'bottle': 'பாட்டில் (Bottle)',
      'strip': 'ஸ்ட்ரிப் (Strip)',
      'kit': 'கிட் (Kit)',
      'consumable_name_min_chars':
          'உபயோகப் பொருள் பெயர் குறைந்தது 3 எழுத்துக்கள் கொண்டிருக்க வேண்டும்',
      'consumable_name_alphabet_mandatory':
          'உபயோகப் பொருள் பெயரில் எழுத்துக்கள் இருக்க வேண்டும், எண்கள் அல்லது குறியீடுகள் மட்டுமே இருக்கக்கூடாது',
      'consumable_name_no_special_chars':
          'உபயோகப் பொருள் பெயரில் சிறப்பு குறியீடுகள் அனுமதிக்கப்படாது',
      'unit_price_bounds_error':
          'அலகு விலை ₹0 முதல் ₹50,000 வரை இருக்க வேண்டும்',
      'procedure_name_min_chars':
          'செயல்முறை பெயர் 3 முதல் 60 எழுத்துக்கள் வரை இருக்க வேண்டும்',
      'procedure_name_alphabet_mandatory':
          'செயல்முறை பெயரில் எழுத்துக்கள் இருக்க வேண்டும், எண்கள் அல்லது குறியீடுகள் மட்டுமே இருக்கக்கூடாது',
      'procedure_name_invalid_chars':
          'செயல்முறை பெயரில் செல்லாத சிறப்பு எழுத்துக்கள் உள்ளன',
      'procedure_charge_bounds_error':
          'செயல்முறைக் கட்டணம் ₹0 முதல் ₹1,00,000 வரை சரியான தொகையாக இருக்க வேண்டும்',
      'required_qty_bounds_error':
          'தேவையான அளவு 1 முதல் 999 வரை இருக்க வேண்டும்',
      'profile_updated_success': 'சுயவிவரம் வெற்றிகரமாக புதுப்பிக்கப்பட்டது!',
      'error_saving_profile': 'சுயவிவரத்தை சேமிப்பதில் பிழை',
      'shift_type': 'ஷிப்ட் வகை',
      'slot_start_time': 'ஷிப்ட் தொடக்க நேரம்',
      'slot_end_time': 'ஷிப்ட் முடிவு நேரம்',
      'working_days': 'பணி நாட்கள்',
      'weekly_off_days': 'வார விடுமுறை நாட்கள்',
      'open_in_new_tab': 'புதிய தாவலில் திறக்கவும்',
      'remove_document': 'ஆவணத்தை நீக்கு',
      'selected_file_size': 'தேர்ந்தெடுக்கப்பட்ட கோப்பின் அளவு',
      'uploaded_file_size': 'பதிவேற்றப்பட்ட கோப்பின் அளவு',

      // Nurse Module - OPD Assistance
      'opd_assistance': 'வெளிநோயாளி உதவி',
      'today_opd_pipeline': 'இன்றைய வெளிநோயாளி வரிசை',
      'walk_in': 'நேரடி வருகை',
      'new_walk_in_entry': 'புதிய நேரடி வருகை பதிவு',
      'waiting_queue': 'காத்திருப்போர் வரிசை',
      'tab_confirmed': 'உறுதி செய்யப்பட்டது',
      'tab_waiting': 'காத்திருப்போர்',
      'tab_consulting': 'ஆலோசனை பெறுவோர்',
      'tab_completed': 'முடிவடைந்தது',
      'tab_cancelled': 'ரத்து செய்யப்பட்டது',
      'consulting_queue': 'ஆலோசனை பெறுவோர்',
      'lab_orders': 'ஆய்வக ஆர்டர்கள்',
      'pharmacy_status': 'மருந்தக நிலை',
      'triage': 'முன்னுரிமை சோதனை',
      'record_vitals': 'முக்கிய அளவீடுகளைப் பதிவு செய்',
      'call_patient': 'நோயாளியை அழைக்கவும்',
      'mark_in_consultation': 'ஆலோசனைக்கு அனுப்பவும்',
      'queue_status': 'வரிசை நிலை',
      'search_opd_hint': 'நோயாளி பெயர், எண் அல்லது அலைபேசி மூலம் தேடவும்...',
      'reset_filters': 'வடிகட்டிகளை மீட்டமை',
      'vitals_recorded_success':
          'முக்கிய அளவீடுகள் வெற்றிகரமாக பதிவு செய்யப்பட்டன!',
      'patient_called': 'நோயாளி ஆலோசனை அறைக்கு அழைக்கப்பட்டார்',
      'consultation_started': 'மருத்துவர் ஆலோசனை தொடங்கியது',

      // Nurse Module - IPD Station & Management
      'ipd_station': 'உள்நோயாளி பிரிவு மேலாண்மை',
      'wards_and_beds': 'வார்டுகள் & படுக்கைகள்',
      'admitted_patients': 'சேர்க்கப்பட்ட நோயாளிகள்',
      'bed_occupancy': 'படுக்கை பயன்பாடு',
      'occupied': 'நிரம்பியுள்ளது',
      'available': 'காலியாக உள்ளது',
      'maintenance': 'பராமரிப்பில்',
      'admit_to_bed': 'படுக்கையில் சேர்க்கவும்',
      'nurse_notes': 'செவிலியர் குறிப்புகள்',
      'medication_admin': 'மருந்து வழங்கல்',
      'shift_handover': 'ஷிப்ட் ஒப்படைப்பு',
      'discharge_patient': 'நோயாளியை வெளியேற்று',
      'patient_info': 'நோயாளி தகவல்',
      'progress_notes': 'முன்னேற்றக் குறிப்புகள்',
      'medication_schedule': 'மருந்து அட்டவணை',
      'doctor_orders': 'மருத்துவர் உத்தரவுகள்',
      'icu_alerts': 'தீவிர சிகிச்சை எச்சரிக்கைகள்',
      'add_progress_note': 'முன்னேற்றக் குறிப்பைச் சேர்',
      'record_dose': 'மருந்து அளவை பதிவு செய்',
      'dose_given': 'வழங்கப்பட்டது',
      'dose_missed': 'தவறியது',
      'dose_delayed': 'தாமதமானது',
      'respiratory_rate': 'சுவாச விகிதம்',
      'vitals_history': 'அளவீடுகள் வரலாறு',
      'vital_signs': 'உயிர் இயல்பு அளவீடுகள்',
      'lab_reports': 'ஆய்வக அறிக்கைகள்',
      'care_plan': 'பராமரிப்புத் திட்டம்',

      // Nurse Module - OT Management
      'ot_pipeline': 'அறுவை சிகிச்சை அரங்கம்',
      'today_ot_pipeline': 'இன்றைய அறுவை சிகிச்சை வரிசை',
      'scheduled_surgeries': 'திட்டமிடப்பட்ட அறுவை சிகிச்சைகள்',
      'in_surgery': 'நடைபெறுகிறது',
      'post_op_care': 'அறுவை சிகிச்சைக்குப் பின் பராமரிப்பு',
      'safety_checklist': 'அறுவை சிகிச்சை பாதுகாப்பு சரிபார்ப்பு',
      'surgeon': 'அறுவை சிகிச்சை மருத்துவர்',
      'anesthetist': 'மயக்க மருந்து மருத்துவர்',
      'ot_room': 'அறுவை சிகிச்சை அரங்கம்',
      'pre_op_vitals': 'அறுவை சிகிச்சைக்கு முந்தைய அளவீடுகள்',
      'post_op_notes': 'அறுவை சிகிச்சைக்குப் பிந்தைய குறிப்புகள்',

      // Nurse Module - Appointments & Booking
      'manage_appointments_desc':
          'நோயாளி முன்பதிவுகளை திட்டமிட்டு நிர்வகிக்கவும்',
      'list_view': 'பட்டியல்',
      'calendar_view': 'நாட்காட்டி',
      'doctor_view': 'மருத்துவர்',
      'confirmed': 'உறுதி செய்யப்பட்டது',
      'waiting': 'காத்திருப்பு',
      'book_new_appointment': 'புதிய முன்பதிவு செய்க',
      'select_department': 'துறையைத் தேர்ந்தெடுக்கவும்',
      'appointment_date': 'முன்பதிவு தேதி',
      'time_slot': 'நேர இடைவெளி',
      'visit_type': 'வருகை வகை',
      'confirm_booking': 'முன்பதிவை உறுதிசெய்',
      'no_available_slots': 'இந்த தேதியில் நேர இடைவெளிகள் இல்லை',

      // Nurse Module - Doctors Directory
      'departments': 'மருத்துவத் துறைகள்',
      'no_doctors_found': 'பொருந்தக்கூடிய மருத்துவர்கள் எவரும் காணப்படவில்லை.',
      'doctor_singular': 'மருத்துவர்',
      'doctors_plural': 'மருத்துவர்கள்',
      'patients_attended': 'பார்த்த நோயாளிகள்',
      'shift_timing': 'பணி நேரம்',
      'view_profile': 'சுயவிவரத்தைக் காண்க',

      // Nurse Module - Overlays & Search
      'matching_patients': 'பொருந்தும் நோயாளிகள்',
      'no_matching_patients': 'பொருந்தும் நோயாளிகள் யாரும் இல்லை',
      'book': 'முன்பதிவு',
      'quick_search': 'விரைவு தேடல்...',
      'search_patients_placeholder': 'நோயாளியை பெயர், ID, தொலைபேசி அல்லது செயல்கள் மூலம் தேடவும்...',
      'to_close': 'மூட',
      'high_risk': 'அதிக ஆபத்து',
      'hypertension': 'உயர் இரத்த அழுத்தம்',
      'view_details': 'விவரங்களைக் காண்க',
      'book_appt': 'முன்பதிவு செய்க',
      'book_pediatric': 'குழந்தை முன்பதிவு',
      'not_provided': 'வழங்கப்படவில்லை',
      'current_vitals': 'தற்போதைய அளவீடுகள்',
      'medical_history': 'மருத்துவ வரலாறு',
      'visits_timeline': 'வருகை காலவரிசை',
      'consultations': 'ஆலோசனைகள்',
      'chief_complaints': 'முக்கிய அறிகுறிகள்',
      'back_to_profile': 'சுயவிவரத்திற்குத் திரும்பு',
      'quick_tag': 'விரைவு',
      'smoking': 'புகைபிடிக்கும் பழக்கம்',
      'alcohol_usage': 'மது அருந்தும் பழக்கம்',

      // Home Visit Execution Screen
      'ready_to_complete_visit': 'இன்றைய வருகையை முடிக்க தயாரா?',
      'ready_to_complete_sub':
          'பராமரிப்பாளர் கையொப்பத்தைப் பெறவும், கட்டண ரசீதை உருவாக்கவும், இன்றைய வருகையை முடித்ததாகக் குறிக்கவும் கிளிக் செய்யவும்.',
      'end_todays_visit': 'இன்றைய வருகையை முடி',
      'session_summary_tracker':
          'இன்றைய அமர்வு சுருக்கம் மற்றும் நேரடி கண்காணிப்பு',
      'session_label': 'அமர்வு',
      'nurse_label': 'செவிலியர்',
      'status_in_progress': 'செயலில் உள்ளது',
      'kit_devices_stat': 'கிட் உபகரணங்கள்',
      'vitals_log_stat': 'உயிரளவுகள் பதிவு',
      'care_notes_stat': 'பராமரிப்பு குறிப்புகள்',
      'meds_procedures_stat': 'மருந்துகள் & நடைமுறைகள்',
      'photos_stat': 'புகைப்படங்கள்',
      'attender_verification_stat': 'பராமரிப்பாளர் சரிபார்ப்பு',
      'pending_status': 'நிலுவை',
      'added_suffix': 'சேர்க்கப்பட்டது',
      'today_entries_suffix': 'இன்றைய பதிவுகள்',
      'today_photos_suffix': 'இன்றைய புகைப்படங்கள்',
      'meds_procedures_count': 'மருந்துகள் / நடைமுறைகள்',
      'carried_used_kit_devices_title':
          '1. கொண்டுவரப்பட்ட & பயன்படுத்தப்பட்ட கிட் சாதனங்கள்',
      'quantity_used': 'பயன்படுத்தப்பட்ட அளவு',
      'total_qty': 'மொத்த அளவு',
      'photo_evidence_upload_gallery':
          'நேர முத்திரையிட்ட புகைப்பட ஆதாரம் பதிவேற்றம் & தொகுப்பு',
      'upload_photo_evidence':
          'நேர முத்திரையிட்ட புகைப்பட ஆதாரத்தை பதிவேற்றவும்',
      'photo_category': 'புகைப்பட வகை',
      'select_photo_category': 'புகைப்பட வகையைத் தேர்ந்தெடுக்கவும்',
      'photo_evidence_file': 'புகைப்பட ஆதாரக் கோப்பு',
      'click_to_browse_upload':
          'படத்தை பதிவேற்ற கிளிக் செய்யவும் (JPG, JPEG, PNG - அதிகபட்சம் 15MB)',
      'browse_file': 'கோப்பைத் தேர்ந்தெடு',
      'photo_category_mandatory':
          'புகைப்பட வகை கட்டாயமாகும். தயவுசெய்து ஒரு வகையைத் தேர்ந்தெடுக்கவும்.',
      'photo_category_required':
          'தயவுசெய்து புகைப்பட வகையைத் தேர்ந்தெடுக்கவும்.',
      'photo_file_mandatory':
          'புகைப்பட சான்று படக் கோப்பு கட்டாயமாகும். தயவுசெய்து ஒரு கோப்பைத் தேர்ந்தெடுக்கவும்.',
      'photo_file_required':
          'பதிவேற்ற படக் கோப்பைத் தேர்ந்தெடுக்கவும் (JPG, JPEG, PNG).',
      'invalid_file_format_with_name':
          'செல்லுபடியாகாத கோப்பு வடிவம்! "{name}" ஆதரிக்கப்படாத பட வடிவம். அனுமதிக்கப்பட்ட வடிவங்கள்: JPG, JPEG, PNG.',
      'invalid_file_format_not_supported':
          'செல்லுபடியாகாத கோப்பு வடிவம்! "{name}" ஆதரிக்கப்படவில்லை. அனுமதிக்கப்பட்ட வடிவங்கள்: JPG, JPEG, PNG.',
      'invalid_image_format_allowed_only':
          'செல்லுபடியாகாத பட வடிவம்! JPG, JPEG மற்றும் PNG கோப்புகள் மட்டுமே ஆதரிக்கப்படுகின்றன.',
      'file_size_exceeds_15mb':
          'கோப்பு அளவு 15 MB வரம்பை விட அதிகமாக உள்ளது ({size}). 15 MBக்கு குறைவான படத்தை தேர்ந்தெடுக்கவும்.',
      'file_size_exceeds_15mb_general':
          'கோப்பு அளவு 15 MB வரம்பை விட அதிகமாக உள்ளது. 15 MBக்கு குறைவான படத்தை தேர்ந்தெடுக்கவும்.',
      'photo_evidence_uploaded_success':
          'புகைப்பட சான்று வெற்றிகரமாக பதிவேற்றப்பட்டது!',
      'caption_min_length':
          'விளக்கக் குறிப்பு வழங்கப்பட்டால் குறைந்தது 3 எழுத்துகள் இருக்க வேண்டும்',
      'caption_max_length':
          'விளக்கக் குறிப்பு 100 எழுத்துகளுக்கு மிகாமல் இருக்க வேண்டும்',
      'caption_must_contain_letters':
          'விளக்கக் குறிப்பில் எழுத்துகள் அல்லது தமிழ் எழுத்துகள் இருக்க வேண்டும், எண்கள் மட்டுமே இருக்கக்கூடாது',
      'caption_no_special_chars':
          'விளக்கக் குறிப்பில் சிறப்பு எழுத்துக்கள் அனுமதிக்கப்படாது',
      'selected_photo_preview': 'தேர்ந்தெடுக்கப்பட்ட புகைப்பட முன்னோட்டம்',
      'selected_image': 'தேர்ந்தெடுக்கப்பட்ட படம்',
      'remove_image': 'படத்தை நீக்கு',
      'done': 'முடிந்தது',
      'preview': 'முன்னோட்டம்',
      'change': 'மாற்று',
      'remove': 'நீக்கு',
      'delete_photo_evidence_confirm_title': 'புகைப்பட சான்றை நீக்கவா?',
      'delete_photo_evidence_confirm_msg':
          'இந்த புகைப்பட சான்றை நிச்சயமாக நீக்க விரும்புகிறீர்களா? இந்த செயலை மாற்ற முடியாது.',
      'photo_evidence_deleted_successfully':
          'புகைப்பட சான்று வெற்றிகரமாக நீக்கப்பட்டது',
      'failed_to_delete_photo_evidence': 'புகைப்பட சான்றை நீக்குவதில் தோல்வி',
      'captured_photo_gallery_title':
          'பதிவு செய்யப்பட்ட நேர முத்திரையிடப்பட்ட புகைப்பட சான்றுகள் தொகுப்பு',
      'just_now': 'சற்று முன்',
      'image_unavailable': 'படம் கிடைக்கவில்லை',
      'uploaded_evidence': 'பதிவேற்றப்பட்ட சான்று',
      'choose_file_pdf_image': 'கோப்பைத் தேர்ந்தெடுக்கவும் (PDF/படம்)',
      'photo_notes_caption':
          'புகைப்படக் குறிப்புகள் / தலைப்பு (விருப்பத்தேர்வு)',
      'photo_notes_hint':
          'எ.கா. காயம் சுத்தம் செய்யப்பட்டு கட்டு போடப்பட்டது (அதிகபட்சம் 100 எழுத்துக்கள்)',
      'upload_photo_evidence_btn': 'புகைப்பட ஆதாரத்தைப் பதிவேற்று',
      'no_records_found': 'பதிவுகள் எதுவும் இல்லை',
      'no_photo_evidence_yet':
          'இந்த அமர்வுக்கு இதுவரை எந்த புகைப்பட ஆதாரமும் பதிவேற்றப்படவில்லை.',
      'log_administered_meds_proc':
          'வழங்கப்பட்ட மருந்துகள் & நடைமுறைகளை பதிவு செய்',
      'add_medicine_btn': 'மருந்து சேர்',
      'add_procedure_item_btn': 'நடைமுறைப் பொருள் சேர்',
      'medicines_history': 'மருந்துகள் வரலாறு',
      'procedures_history': 'நடைமுறைகள் வரலாறு',
      'no_medicines_recorded_yet':
          'இந்த அமர்வுக்கு இதுவரை எந்த மருந்துகளும் பதிவு செய்யப்படவில்லை.',
      'no_procedures_recorded_yet':
          'இந்த அமர்வுக்கு இதுவரை எந்த நடைமுறைகளும் பதிவு செய்யப்படவில்லை.',
      'nursing_notes_care_activities':
          'செவிலியர் குறிப்புகள் & பராமரிப்பு நடவடிக்கைகள்',
      'record_nursing_care_entry': 'செவிலியர் பராமரிப்புப் பதிவை உள்ளிடுக',
      'nursing_notes_observations': 'செவிலியர் குறிப்புகள் & கவனிப்புகள்',
      'enter_clinical_observations':
          'மருத்துவ கவனிப்புகள், பொதுவான உடல்நிலை மற்றும் கருத்துகளை உள்ளிடவும்...',
      'dressing_procedures_details':
          'டிரஸ்ஸிங் நடைமுறைகள் & காய பராமரிப்பு விவரங்கள்',
      'describe_wound_site':
          'காயத்தின் இடம், பயன்படுத்திய மருந்து, கட்டு விவரங்களை விவரிக்கவும்...',
      'nail_trimming_hygiene':
          'நகங்களை வெட்டுதல் & சுகாதாரப் பராமரிப்பு நடவடிக்கை செய்யப்பட்டது',
      'check_nail_trimming':
          'வருகையின் போது நகம் வெட்டுதல் அல்லது கால் பராமரிப்பு செய்யப்பட்டதா எனக் குறிக்கவும்.',
      'nursing_care_history': 'செவிலியர் பராமரிப்பு வரலாறு',
      'no_nursing_care_recorded':
          'இந்த அமர்வுக்கு இதுவரை எந்த பராமரிப்பு நடவடிக்கைகளும் பதிவு செய்யப்படவில்லை.',
      'save_care_entry': 'பராமரிப்புப் பதிவைச் சேமி',
      'saving': 'சேமிக்கிறது...',
      'record_patient_vitals_entry': 'நோயாளி உயிரளவுகளைப் பதிவு செய்க',
      'track_manage_vitals':
          'வருகையின் போது நோயாளியின் உயிரளவுகளைக் கண்காணித்து நிர்வகிக்கவும்.',
      'add_vitals_entry_btn': 'உயிரளவு பதிவைச் சேர்',
      'patient_vitals_history_log': 'நோயாளி உயிரளவுகள் வரலாற்றுப் பதிவு',
      'no_vitals_recorded_yet':
          'இந்த அமர்வுக்கு இதுவரை எந்த உயிரளவுகளும் பதிவு செய்யப்படவில்லை.',

      // Book Appointment Form
      'back_to_appointments': 'முன்பதிவுகளுக்குத் திரும்பு',
      'book_appointment_sub': 'நோயாளிக்கு புதிய முன்பதிவைத் திட்டமிடுங்கள்',
      'select_patient_req': 'நோயாளியைத் தேர்ந்தெடுக்கவும் *',
      'collect_vitals': 'உயிரளவுகளைப் பெறவும்',
      'sugar_level_plain': 'சர்க்கரை அளவு',
      'visit_details': 'வருகை விவரங்கள்',
      'appointment_type_req': 'முன்பதிவு வகை *',
      'select_appointment_type': 'முன்பதிவு வகையைத் தேர்ந்தெடுக்கவும்',
      'appointment_type_required': 'முன்பதிவு வகை தேவை',
      'reason_req': 'காரணம் *',
      'reason_hint': 'எ.கா. வழக்கமான பரிசோதனை, காய்ச்சல் போன்றவை',
      'department_doctor': 'துறை & மருத்துவர்',
      'department_req': 'துறை *',
      'select_doctor_req': 'மருத்துவரைத் தேர்ந்தெடுக்கவும் *',
      'no_doctors_available': 'மருத்துவர்கள் யாரும் இல்லை',
      'date_and_time': 'தேதி & நேரம்',
      'appointment_date_req': 'முன்பதிவு தேதி *',
      'available_time_slots_req': 'கிடைக்கும் நேர இடைவெளிகள் *',
      'no_slots_today': 'இன்றைக்கு இனி நேர இடைவெளிகள் எதுவும் இல்லை',
      'appointment_summary': 'முன்பதிவு சுருக்கம்',
      'patient_name_label': 'நோயாளி',
      'patient_vitals_label': 'நோயாளி உயிரளவுகள்',
      'doctor_label': 'மருத்துவர்',
      'date_heading': 'தேதி',
      'time_heading': 'நேரம்',
      'type_heading': 'வகை',
      'appointment_booked_success': 'முன்பதிவு வெற்றிகரமாக செய்யப்பட்டது!',
      'uploading': 'பதிவேற்றுகிறது...',
      'updating': 'புதுப்பிக்கிறது...',
      'processing': 'செயலாக்குகிறது...',
      'record_medicine_item': 'மருந்துப் பொருளைப் பதிவு செய்',
      'edit_medicine_item': 'மருந்துப் பொருளைத் திருத்து',
      'medicine_type_req': 'மருந்து வகை *',
      'regular': 'வழக்கமான',
      'stat': 'உடனடி (STAT)',
      'stat_single_dose': 'STAT (உடனடி ஒற்றை டோஸ்)',
      'medicine_name_req': 'மருந்தின் பெயர் *',
      'select_medicine_hint':
          'மருந்தைத் தேர்ந்தெடுக்கவும் அல்லது உள்ளிடவும் (எ.கா. பாராசிட்டமால்)',
      'please_enter_medicine_name':
          'தயவுசெய்து மருந்தின் பெயரைத் தேர்ந்தெடுக்கவும் அல்லது உள்ளிடவும்',
      'please_select_given_time_stat':
          'தயவுசெய்து STAT மருந்துக்கான நேரத்தைத் தேர்ந்தெடுக்கவும்',
      'select_food_relation': 'உணவு தொடர்பைத் தேர்ந்தெடுக்கவும்',
      'qty_req': 'அளவு *',
      'food_relation': 'உணவு தொடர்பு',
      'after_food': 'உணவுக்குப் பின்',
      'before_food': 'உணவுக்கு முன்',
      'with_food': 'உணவுடன்',
      'frequency': 'அடிக்கடி உட்கொள்ளும் முறை (Frequency)',
      'frequency_req': 'அடிக்கடி உட்கொள்ளும் முறை (1 - 0 - 1 - 0) *',
      'duration': 'கால அளவு (Duration)',
      'given_time_req': 'வழங்கப்பட்ட நேரம் *',
      'days': 'நாட்கள்',
      'morning_abbr': 'ம',
      'afternoon_abbr': 'மத்',
      'evening_abbr': 'மா',
      'night_abbr': 'இர',
      'stat_single_dose_display': 'STAT - ஒரே ஒரு மருந்து',
      'save_medicine_item': 'மருந்துப் பொருளைச் சேமி',
      'update_medicine_item': 'மருந்துப் பொருளைப் புதுப்பி',
      'record_procedure_item': 'நடைமுறைப் பொருளைப் பதிவு செய்',
      'edit_procedure_item': 'நடைமுறைப் பொருளைத் திருத்து',
      'procedure_name_req': 'நடைமுறையின் பெயர் *',
      'select_procedure_hint':
          'நடைமுறையைத் தேர்ந்தெடுக்கவும் அல்லது தட்டச்சு செய்யவும்',
      'procedure_charge': 'நடைமுறை கட்டணம் (₹)',
      'save_procedure_item': 'நடைமுறைப் பொருளைச் சேமி',
      'update_procedure_item': 'நடைமுறைப் பொருளைப் புதுப்பி',
      'record_patient_vital_signs': 'நோயாளி உயிரளவுகளைப் பதிவு செய்',
      'update_patient_vital_signs': 'நோயாளி உயிரளவுகளைப் புதுப்பி',
      'systolic_bp_req': 'சிஸ்டாலிக் ரத்த அழுத்தம் (mmHg) *',
      'diastolic_bp_req': 'டயஸ்டாலிக் ரத்த அழுத்தம் (mmHg) *',
      'pulse_rate_req': 'நாடித்துடிப்பு வீதம் (bpm) *',
      'temperature_req': 'உடல் வெப்பநிலை (°F) *',
      'spo2_req': 'ஆக்சிஜன் அளவு SpO2 (%) *',
      'blood_sugar_label': 'ரத்த சர்க்கரை (mg/dL)',
      'weight_label': 'எடை (kg)',
      'height_label': 'உயரம் (cm)',
      'save_vitals_entry': 'உயிரளவு பதிவைச் சேமி',
      'update_vitals_entry': 'உயிரளவு பதிவைப் புதுப்பி',
      'attender_full_name_req': 'பராமரிப்பாளர் முழுப்பெயர் *',
      'attender_relationship_req': 'பராமரிப்பாளர் உறவுமுறை *',
      'attender_signature_pad_req': 'பராமரிப்பாளர் டிஜிட்டல் கையொப்ப பலகை *',
      'draw_signature_here': 'பராமரிப்பாளர் கையொப்பத்தை இங்கே வரையவும்',
      'draw_signature_hint':
          'மவுஸ் அல்லது தொடுதல் மூலம் கையொப்பத்தை இங்கே வரையவும்...',
      'clear_signature': 'கையொப்பத்தை அழிக்கவும்',
      'end_visit_attender_verification':
          'வருகை முடிவு & பராமரிப்பாளர் சரிபார்ப்பு',
      'complete_visit_create_invoice': 'வருகையை முடித்து ரசீது உருவாக்கவும்',
      'verify_visit_generate_invoice':
          'வருகையைச் சரிபார்த்து பில்லிங் ரசீது உருவாக்கவும்',
      'home_visit_completed_verified':
          'வீட்டு வருகை நிறைவடைந்தது & சரிபார்க்கப்பட்டது',
      'visit_completed_invoice_generated':
          'இன்றைய வீட்டு வருகை நிறைவு செய்யப்பட்டு விலைப்பட்டியல் உருவாக்கப்பட்டது!',
      'visit_complete_invoice_failed':
          'வருகையை நிறைவு செய்து விலைப்பட்டியல் உருவாக்குவதில் தோல்வி ஏற்பட்டது. மீண்டும் முயற்சிக்கவும்.',
      'verified_attender_name': 'சரிபார்க்கப்பட்ட பராமரிப்பாளர் பெயர்',
      'relationship': 'உறவுமுறை',
      'all_entries': 'அனைத்துப் பதிவுகள்',
      'todays_entries': 'இன்றைய பதிவுகள்',
      'abnormal_vitals': 'இயல்புக்கு மாறான உயிரளவுகள்',
      'todays_hourly_vitals_title': '2. இன்றைய மணிநேர முக்கிய அளவீடுகள் பதிவு',
      'no_vitals_logged_today':
          'இன்று அளவீடுகள் எதுவும் பதிவு செய்யப்படவில்லை.',
      'recorded_at': 'பதிவு செய்யப்பட்ட நேரம்',
      'todays_nursing_care_title':
          '3. இன்றைய செவிலியர் பராமரிப்பு & டிரஸ்ஸிங் பதிவுகள்',
      'no_care_recorded_today':
          'இன்று பராமரிப்பு செயல்பாடுகள் எதுவும் பதிவு செய்யப்படவில்லை.',
      'todays_meds_procedures_title': '4. இன்றைய மருந்துகள் & நடைமுறைகள்',
      'no_meds_logged_today':
          'இன்று மருந்துகள் அல்லது நடைமுறைகள் எதுவும் பதிவு செய்யப்படவில்லை.',
      'todays_photo_evidence_title': '5. இன்றைய புகைப்பட ஆதாரம்',
      'no_photos_uploaded_today':
          'இன்று புகைப்பட ஆதாரம் எதுவும் பதிவேற்றப்படவில்லை.',
      'patient_attender_verification_title':
          'நோயாளி பராமரிப்பாளர் சரிபார்ப்பு & டிஜிட்டல் கையொப்பம்',
      'attender_verification_sub':
          'வருகையை முடித்து ரசீது பெற விவரங்களை பதிவு செய்து கையொப்பம் பெறவும்.',
      'relationship_label': 'உறவுமுறை',
      'generating_invoice': 'பில்லிங் ரசீது உருவாக்கப்படுகிறது...',
      'voice_to_text': 'குரல் வழி தட்டச்சு',
      'stop_voice_input': 'குரல் பதிவை நிறுத்து',
      'speak_in_tamil': 'தமிழில் பேசவும்',
      'speak_in_english': 'ஆங்கிலத்தில் பேசவும்',

      // View Summary & Care History Timeline
      'daily_home_nursing_care_history':
          'தினசரி வீட்டு செவிலியர் பராமரிப்பு வரலாறு',
      'select_day_session_card_desc':
          'முழு விவரங்களைக் காண கீழே உள்ள ஒரு நாள் அமர்வு அட்டையைத் தேர்ந்தெடுக்கவும்.',
      'recorded_care_sessions_timeline':
          'பதிவுசெய்யப்பட்ட பராமரிப்பு அமர்வுகள் காலவரிசை:',
      'day_caps': 'நாள்',
      'day_label': 'நாள்',
      'care_session': 'பராமரிப்பு அமர்வு',
      'total_bill': 'மொத்த பில்:',
      'view_day_details': 'நாள் {day} விவரங்களைக் காண்க',
      'back_to_all_sessions_overview':
          'அனைத்து அமர்வுகள் கண்ணோட்டத்திற்கு திரும்பு',
      'care_session_verified_billed':
          'பராமரிப்பு அமர்வு சரிபார்க்கப்பட்டு பில் செய்யப்பட்டது',
      'home_visit_care_discontinued_stopped':
          'வீட்டுப் பராமரிப்பு சேவை நிறுத்தப்பட்டது',
      'verified': 'சரிபார்க்கப்பட்டது',
      'stopped': 'நிறுத்தப்பட்டது',
      'scheduled_status': 'திட்டமிடப்பட்டது',
      'care_plan_stopped_desc':
          'இந்த நோயாளிக்கான பராமரிப்புத் திட்டம் நிறுத்தப்பட்டது.',
      'session_locked_billed_msg':
          'அனைத்து முக்கிய அறிகுறிகள், செவிலியர் நடைமுறைகள், மருந்துகள், புகைப்பட ஆதாரங்கள் மற்றும் உதவியாளர் கையொப்பம் {date} க்காக பூட்டப்பட்டு பில் செய்யப்பட்டுள்ளன. அடுத்த திட்டமிட்ட தேதியில் காலை 7:00 மணிக்கு வருகை செயல்படுத்தல் திறக்கப்படும்.',
      'invoice_num_label': 'விலைப்பட்டியல் எண்:',
      'payment_status_label': 'கட்டண நிலை:',
      'total_amount_label': 'மொத்தத் தொகை:',
      'view_itemized_invoice': 'விரிவான விலைப்பட்டியலைக் காண்க',
      'billing_pending': 'பில்லிங் & விலைப்பட்டியல்: உருவாக்கப்படவில்லை',
      'billing_pending_desc': 'வருகை, பராமரிப்பு நடைமுறைகள் மற்றும் நுகர்பொருட்களுக்கான அதிகாரப்பூர்வ விலைப்பட்டியலை உருவாக்கவும்.',
      'generate_bill_invoice': 'பில் மற்றும் விலைப்பட்டியல் உருவாக்கவும்',
      'generate_bill': 'பில் உருவாக்கவும்',
      'view_invoice': 'விலைப்பட்டியலைக் காண்க',
      'unbilled': 'பில் செய்யப்படவில்லை',
      'enter_valid_fee': 'சரியான தொகையை உள்ளிடவும் (₹0 - ₹50,000)',
      'patient_attender_overview': 'நோயாளி & உதவியாளர் கண்ணோட்டம்',
      'scheduled_date_label': 'திட்டமிடப்பட்ட தேதி',
      'assigned_nurse_label': 'ஒதுக்கப்பட்ட செவிலியர்',
      'verified_attender_label': 'சரிபார்க்கப்பட்ட உதவியாளர்',
      'attender_relation_label': 'உதவியாளர் உறவுமுறை',
      'signed_at_label': 'கையொப்பமிட்ட நேரம்',
      'visit_address_label': 'வருகை முகவரி',
      'recorded_hourly_vitals_log':
          'பதிவுசெய்யப்பட்ட மணிநேர முக்கிய அறிகுறிகள் பதிவு',
      'no_vitals_recorded_day':
          'நாள் {day} ({date}) க்கு முக்கிய அறிகுறிகள் எதுவும் பதிவு செய்யப்படவில்லை.',
      'bp_unit': 'இரத்த அழுத்தம் (mmHg)',
      'pulse_unit': 'நாடித் துடிப்பு (bpm)',
      'spo2_unit': 'SpO2 (%)',
      'temp_unit': 'வெப்பநிலை (°F)',
      'sugar_unit': 'சர்க்கரை அளவு (mg/dL)',
      'nursing_care_procedure_records':
          'செவிலியர் பராமரிப்பு மற்றும் செயல்முறை பதிவுகள்',
      'no_nursing_care_recorded_day':
          'நாள் {day} ({date}) க்கு செவிலியர் குறிப்புகள் அல்லது கட்டு கட்டும் நடைமுறைகள் எதுவும் பதிவு செய்யப்படவில்லை.',
      'recorded_on_label': 'பதிவு செய்யப்பட்ட நேரம்:',
      'nursing_notes_label': 'செவிலியர் குறிப்புகள்',
      'dressing_procedure_label': 'கட்டு கட்டும் செயல்முறை',
      'nail_trimming_hygiene_label': 'நகங்கள் வெட்டுதல் / சுகாதார பராமரிப்பு',
      'other_care_activities_label': 'பிற பராமரிப்பு நடவடிக்கைகள்',
      'administered_medicines_consumables':
          'வழங்கப்பட்ட மருந்துகள் மற்றும் நுகர்பொருட்கள்',
      'no_meds_consumables_recorded_day':
          'நாள் {day} ({date}) க்கு மருந்துகள் அல்லது நுகர்பொருட்கள் எதுவும் வழங்கப்படவில்லை.',
      'medicines_administered_label': 'வழங்கப்பட்ட மருந்துகள்:',
      'consumables_used_label': 'பயன்படுத்தப்பட்ட நுகர்பொருட்கள்:',
      'qty_prefix': 'அளவு:',
      'freq_prefix': 'அதிர்வெண்:',
      'duration_prefix': 'கால அளவு:',
      'given_time_prefix': 'கொடுக்கப்பட்ட நேரம்:',
      'timestamped_photo_evidence_gallery':
          'நேர முத்திரையிடப்பட்ட புகைப்பட ஆதார தொகுப்பு',
      'no_photos_uploaded_day':
          'நாள் {day} ({date}) க்கு நேர முத்திரையிடப்பட்ட புகைப்பட ஆதாரம் எதுவும் பதிவேற்றப்படவில்லை.',
      'evidence_label': 'ஆதாரம்',
      'unpaid': 'செலுத்தப்படாதது',
      'discharge_summary_card': 'டிஸ்சார்ஜ் சுருக்க அட்டை',
      'gender_age_label': 'பாலினம் / வயது',
      'years_abbr': 'ஆண்டுகள்',
      'treating_doctor_label': 'சிகிச்சையளிக்கும் மருத்துவர்',
      'bed_number_label': 'படுக்கை எண்',
      'admission_date_label': 'அனுமதி தேதி',
      'discharge_date_label': 'டிஸ்சார்ஜ் தேதி',
      'discharge_advice_summary_label': 'டிஸ்சார்ஜ் ஆலோசனை & சுருக்கம்:',
      'no_summary_recorded': 'சுருக்கம் எதுவும் பதிவு செய்யப்படவில்லை.',
      'net_total_bill_amount': 'மொத்த பில் தொகை:',
      'close_and_complete': 'மூடி முடிக்கவும்',
      'home_visit_billing_invoice': 'வீட்டுப் பராமரிப்பு விலைப்பட்டியல்',
      'itemized_service_care_charges':
          'சேவை மற்றும் பராமரிப்புக் கட்டண விவரங்கள்:',
      'service_item_description': 'சேவை / பொருள் விவரம்',
      'unit_price': 'அலகு விலை',
      'subtotal_header': 'கூட்டுத்தொகை',
      'visit_attender_feedback': 'வருகை & உதவியாளர் பின்னூட்டம்',
      'home_visit_consultation_fee': 'வீட்டுப் பராமரிப்பு ஆலோசனை கட்டணம் (₹)',
      'consultation_fee_label': 'ஆலோசனை & செவிலியர் கட்டணம்',
      'edit_consultation_fee': 'ஆலோசனை கட்டணத்தை மாற்றுக',
      'fee_amount_label': 'கட்டணத் தொகை (₹)',
      'fee_required': 'ஆலோசனை கட்டணத்தை உள்ளிடவும்',
      'enter_valid_fee': 'சரியான தொகையை உள்ளிடவும் (₹0 - ₹50,000)',
      'fee_updated_success': 'கட்டணம் வெற்றிகரமாக மாற்றப்பட்டது',
      'stop_home_visit_care_title': 'வீட்டுப் பராமரிப்பு சேவையை நிறுத்து',
      'terminate_cancel_care_plan': 'பராமரிப்புத் திட்டத்தை ரத்து செய்',
      'stop_care_plan_warning':
          'இப்படிவத்தை நிரப்புவது {patient}-க்கான அனைத்து அடுத்தகட்ட வீட்டுப் பராமரிப்பையும் நிறுத்தி, செயல்படும் திட்டத்தை ரத்து செய்யும்.',
      'select_reason_to_stop':
          'பராமரிப்பை நிறுத்த காரணத்தைத் தேர்ந்தெடுக்கவும் *',
      'select_reason_hint': 'காரணத்தைத் தேர்ந்தெடுக்கவும்',
      'remarks_nurse_handover_notes':
          'குறிப்புகள் / செவிலியர் ஒப்படைப்பு குறிப்புகள் (விருப்பமானது):',
      'stop_notes_hint':
          'விவரங்களை உள்ளிடவும் (எ.கா., 5 நாள் பராமரிப்புக்குப் பின் நோயாளி குணமடைந்து உதவியாளர் நிறுத்தக் கோரினார்)...',
      'go_back': 'திரும்பிச் செல்',
      'confirm_stop_care': 'பராமரிப்பை நிறுத்துவதை உறுதிசெய்',
      'stopping_care': 'நிறுத்தப்படுகிறது...',
      'rel_father': 'தந்தை',
      'rel_mother': 'தாய்',
      'rel_son': 'மகன்',
      'rel_daughter': 'மகள்',
      'rel_spouse': 'துணைவர் / மனைவி',
      'rel_brother': 'சகோதரன்',
      'rel_sister': 'சகோதரி',
      'rel_guardian': 'பாதுகாவலர்',
      'reason_cured': 'நோயாளி குணமடைந்துவிட்டார் / முழுமையாக குணமடைந்தார்',
      'reason_patient_requested': 'நோயாளி / உதவியாளர் நிறுத்தக் கோரினார்',
      'reason_admitted_hospital':
          'மருத்துவமனையில் அனுமதிக்கப்பட்டார் / IPD சிகிச்சை',
      'reason_doctor_advice':
          'மருத்துவர் அறிவுரை / பராமரிப்பு திட்டம் நிறைவடைந்தது',
      'reason_relocated': 'நோயாளி இடம் மாறிவிட்டார் / தொடர்புகொள்ள இயலவில்லை',
      'reason_financial': 'நிதி / கட்டணக் கட்டுப்பாடுகள்',
      'reason_other': 'பிற காரணம்',
      'attender_label': 'உதவியாளர்',
      'captured_at_label': 'எடுக்கப்பட்ட நேரம்:',
      'open_image_new_tab': 'புதிய தாவலில் படத்தைத் திறக்கவும்',
      'delete_photo_evidence': 'புகைப்பட ஆதாரத்தை நீக்கு',
      'close_preview': 'முன்னோட்டத்திலிருந்து வெளியேறு',
      'full_image_preview_unavailable':
          'முழு அளவு பட முன்னோட்டம் கிடைக்கவில்லை',
      'uploaded_evidence_file': 'பதிவேற்றப்பட்ட ஆதாரக் கோப்பு',
      'stat_given_immediately': 'STAT - உடனடியாக வழங்கப்பட்டது (ஒற்றை டோஸ்)',
      'recorded_time_unspecified':
          'பதிவு செய்யப்பட்டது (நேரம் குறிப்பிடப்படவில்லை)',

      // Appointments & Clinic Dropdowns
      'appt_type_routine': 'வழக்கமான பரிசோதனை (Routine)',
      'appt_type_follow_up': 'தொடர் சிகிச்சை (Follow Up)',
      'appt_type_new_visit': 'புதிய வருகை (New Visit)',
      'appt_type_scheduled': 'திட்டமிடப்பட்டது (Scheduled)',
      'appt_type_emergency': 'அவசர சிகிச்சை (Emergency)',
      'appt_type_home_visit': 'வீட்டு வருகை (Home Visit)',

      'dept_gen_medicine': 'பொது மருத்துவம் (General Medicine)',
      'dept_cardiology': 'இதயவியல் (Cardiology)',
      'dept_pediatrics': 'குழந்தைகள் நலம் (Pediatrics)',
      'dept_orthopedics': 'எலும்பியல் (Orthopedics)',
      'dept_dermatology': 'தோல் மருத்துவம் (Dermatology)',
      'dept_gynecology': 'மகளிர் நலம் (Gynecology)',
      'dept_neurology': 'நரம்பியல் (Neurology)',
      'dept_ent': 'காது, மூக்கு, தொண்டை (ENT)',
      'dept_ophthalmology': 'கண் மருத்துவம் (Ophthalmology)',
      'dept_dental': 'பல் மருத்துவம் (Dental)',
      'dept_psychiatry': 'மனநல மருத்துவம் (Psychiatry)',
      'dept_surgery': 'பொது அறுவை சிகிச்சை (General Surgery)',

      'status_confirmed': 'உறுதி செய்யப்பட்டது (Confirmed)',
      'status_waiting': 'காத்திருப்பில் (Waiting)',
      'status_in_consultation': 'பரிசோதனையில் (In Consultation)',
      'status_completed': 'நிறைவடைந்தது (Completed)',
      'status_no_show': 'வரவில்லை (No Show)',
      'status_cancelled': 'ரத்து செய்யப்பட்டது (Cancelled)',

      // Home Visit Execution Dropdowns
      'photo_cat_dressing_pre': 'டிரஸ்ஸிங் முன் காயம் படம்',
      'photo_cat_dressing_post': 'டிரஸ்ஸிங் பின் காயம் படம்',
      'photo_cat_care_activity': 'பராமரிப்பு சான்று படம்',
      'photo_cat_general_care': 'பொது வருகை புகைப்படம்',

      'food_after': 'உணவுக்குப் பின் (After Food)',
      'food_before': 'உணவுக்கு முன் (Before Food)',
      'food_with': 'உணவுடன் (With Food)',

      'freq_once_daily': 'ஒரு முறை (தினசரி 1x)',
      'freq_twice_daily': '2 முறை (தினசரி 2x)',
      'freq_thrice_daily': '3 முறை (தினசரி 3x)',
      'freq_every_4_hours': 'ஒவ்வொரு 4 மணி நேரத்திற்கு (6x)',

      'cat_device': 'சாதனம் (Device)',
      'cat_equipment': 'உபகரணம் (Equipment)',
      'cat_kit': 'தொகுப்பு (Kit)',
      'cat_monitoring_tool': 'கண்காணிப்பு கருவி (Monitoring Tool)',
      'cat_accessories': 'துணைப் பொருட்கள் (Accessories)',

      'kit_bp_apparatus': 'இரத்த அழுத்த கருவி (BP Apparatus)',
      'kit_stethoscope': 'ஸ்டெதாஸ்கோப் (Stethoscope)',
      'kit_thermometer': 'வெப்பநிலை மானி (Thermometer)',
      'kit_glucometer': 'குளூகோமீட்டர் தொகுப்பு (Glucometer Kit)',
      'kit_pulse_oximeter': 'பல்ஸ் ஆக்சிமீட்டர் (Pulse Oximeter)',
      'kit_nebulizer': 'நெபுலைசர் கருவி (Nebulizer Machine)',
      'kit_ecg_machine': 'ஈசிஜி கருவி (ECG Machine)',
      'kit_oxygen': 'ஆக்ஸிஜன் சிலிண்டர் (Oxygen Cylinder)',
      'kit_suction': 'சக்ஷன் கருவி (Suction Machine)',
      'kit_dressing': 'டிரஸ்ஸிங் உபகரண தொகுப்பு (Dressing Kit)',
      'kit_item_other': 'பிற உபகரணங்கள் (Type Custom Kit Item...)',
      'session': 'அமர்வு',
      'recorded_on': 'பதிவு செய்த நேரம்',
      'meds_short': 'மருந்துகள்',
      'procedures_short': 'நடைமுறைகள்',
      'meds_administered_today_no_fee':
          'இன்று வழங்கப்பட்ட மருந்துகள் (கட்டணம் இல்லை):',
      'recorded_procedures_consumables':
          'பதிவு செய்யப்பட்ட நடைமுறைகள் & உபயோகப் பொருட்கள்:',
      'charge': 'கட்டணம்',
      'dressing_procedure': 'டிரஸ்ஸிங் நடைமுறை',
      'other_care_activities': 'பிற பராமரிப்பு நடவடிக்கைகள்',
      'consumables_recorded_today':
          'இன்று பதிவு செய்யப்பட்ட உபயோகப் பொருட்கள்:',

      // Home Visit List Dropdowns
      'discontinue_reason_cured': 'நோயாளி பூரண குணமடைந்தார் (Fully Recovered)',
      'discontinue_reason_requested':
          'நோயாளி / பராமரிப்பாளர் வேண்டுகோள் (Requested)',
      'discontinue_reason_admitted':
          'மருத்துவமனையில் அனுமதிக்கப்பட்டார் (IPD Admitted)',
      'discontinue_reason_plan_ended':
          'மருத்துவர் ஆலோசனை / பராமரிப்பு நிறைவு (Care Ended)',
      'discontinue_reason_other': 'பிற காரணங்கள் (Other Reason)',
      'stop_discontinue_care_session_title':
          'பராமரிப்பு அமர்வை நிறுத்து / ரத்து செய்',
      'stop_care_session_confirm_msg':
          '{session} பராமரிப்பு அமர்வை {patient}-க்காக நிறுத்த நிச்சயமாக விரும்புகிறீர்களா?',
      'select_discontinuation_reason':
          'நிறுத்துவதற்கான காரணத்தைத் தேர்ந்தெடுக்கவும்:',
      'search_select_reason': 'காரணத்தைத் தேடித் தேர்ந்தெடுக்கவும்',
      'additional_notes_remarks_optional':
          'கூடுதல் குறிப்புகள் / விவரங்கள் (விருப்பமானது):',
      'reason_notes_hint':
          'காரணக் குறிப்புகளை உள்ளிடவும் (எ.கா. நோயாளி குணமடைந்துவிட்டார்)...',
      'select_valid_reason': 'சரியான காரணத்தைத் தேர்ந்தெடுக்கவும்',
      'stop_care_session_btn': 'அமர்வை நிறுத்து',
      'care_session_stopped_success':
          '{patient}-க்கான {session} பராமரிப்பு அமர்வு வெற்றிகரமாக நிறுத்தப்பட்டது.',

      'shift_morning': 'காலை ஷிப்ட் (09:00 AM - 06:00 PM)',
      'shift_night': 'இரவு ஷிப்ட் (06:00 PM - 09:00 AM)',
      'shift_custom': 'தனிப்பயன் நேரம் (Custom Time)',

      // Schedule Home Visit Dialog & Form
      'schedule_new_home_visit':
          'புதிய வீட்டு வருகை',
      'schedule_home_visit_desc':
          'வீட்டுப் பராமரிப்பு வருகையைத் திட்டமிட செவிலியரை ஒதுக்கி, நோயாளியைத் தேர்ந்தெடுக்கவும்.',
      'select_patient_label': 'நோயாளியைத் தேர்ந்தெடுக்கவும்:',
      'select_patient_name_id': 'நோயாளியைத் தேர்ந்தெடுக்கவும் (பெயர் & எண்):',
      'select_patient_name_id_hint':
          'நோயாளியைத் தேர்ந்தெடுக்கவும் (பெயர் & எண்)',
      'loading_patients_list': 'நோயாளிகள் பட்டியல் ஏற்றப்படுகிறது...',
      'no_patients_available': 'திட்டமிட நோயாளிகள் யாரும் இல்லை.',
      'select_nurse': 'செவிலியரைத் தேர்ந்தெடுக்கவும்:',
      'select_nurse_hint': 'செவிலியரைத் தேர்ந்தெடுக்கவும்',
      'no_address_recorded': 'முகவரி எதுவும் பதிவு செய்யப்படவில்லை',
      'select_patient_to_view_address':
          'முகவரியைக் காண நோயாளியைத் தேர்ந்தெடுக்கவும்',
      'scheduled_date': 'திட்டமிடப்பட்ட தேதி:',
      'shift_scheduled_time': 'ஷிப்ட் & திட்டமிடப்பட்ட நேரம்:',
      'select_shift_time_hint': 'ஷிப்ட் / நேரத்தைத் தேர்ந்தெடுக்கவும்',
      'select_custom_scheduled_time':
          'தனிப்பயன் திட்டமிடப்பட்ட நேரத்தைத் தேர்ந்தெடுக்கவும்',
      'schedule_visit_action': 'வருகையைத் திட்டமிடு',
      'scheduling_in_progress': 'திட்டமிடப்படுகிறது...',
      'select_valid_patient_error':
          'வீட்டுப் பராமரிப்பு வருகையைத் திட்டமிட சரியான நோயாளியைத் தேர்ந்தெடுக்கவும்.',
      'nurse_already_scheduled_warning':
          'செவிலியர் "{nurse}" ஏற்கனவே "{patient}"-க்காக {date} அன்று {time}-க்கு ஒதுக்கப்பட்டுள்ளது.',
      'visit_already_scheduled_warning':
          'நோயாளி "{patient}"-க்காக {date} அன்று {time}-க்கு ஏற்கனவே ஒரு வீட்டுப் பராமரிப்பு வருகை திட்டமிடப்பட்டுள்ளது. நீங்கள் மற்றொரு ஷிப்டை (எ.கா. இரவு ஷிப்ட்) வேறு நேரத்தில் திட்டமிடலாம்.',
      'home_visit_scheduled_success_nurse':
          'வீட்டுப் பராமரிப்பு வருகை {visitNum} ({time}) நோயாளி {patient}-க்கு செவிலியர் {nurse}-உடன் வெற்றிகரமாக திட்டமிடப்பட்டது!',
      'home_visit_scheduled_success':
          'வீட்டுப் பராமரிப்பு வருகை {visitNum} ({time}) வெற்றிகரமாக திட்டமிடப்பட்டது!',
      'failed_to_schedule_visit':
          'வீட்டுப் பராமரிப்பு வருகையைத் திட்டமிடுவதில் தோல்வி.',
      'start_home_visit_session': 'வீட்டுப் பராமரிப்பு வருகையைத் தொடங்கவும்',
      'resume_home_visit_session': 'வீட்டுப் பராமரிப்பு வருகையைத் தொடரவும்',
      'record_visit_start_time_desc':
          'நோயாளியின் உயிரளவுகளை அணுகுவதற்கு முன் வருகை தொடக்க நேரத்தைப் பதிவு செய்யவும்.',
      'confirm_visit_resume_time_desc':
          'நோயாளியின் உயிரளவுகள் மற்றும் பராமரிப்பை நிர்வகிப்பதற்கு முன் வருகை தொடரும் நேரத்தை உறுதிப்படுத்தவும்.',
      'session_patient_label': 'நோயாளி',
      'executing_nurse_label': 'செயல்படுத்தும் செவிலியர்',
      'visit_start_time': 'வருகை தொடக்க நேரம்',
      'visit_resume_time': 'வருகை தொடரும் நேரம்',
      'select_visit_start_time': 'வருகை தொடக்க நேரத்தைத் தேர்ந்தெடுக்கவும்',
      'select_start_time_hint': 'தொடக்க நேரத்தைத் தேர்ந்தெடுக்கவும்',
      'start_time_required': 'தொடக்க நேரம் தேவை',
      'tap_adjust_start_time_hint':
          'தேவைப்பட்டால் வருகை தொடக்க நேரத்தை மாற்ற தட்டவும்.',
      'start_today_visit_session': 'இன்றைய வருகை அமர்வைத் தொடங்கவும்',
      'record_today_visit_start_time_desc':
          'இன்றைய நோயாளி உயிரளவுகள் மற்றும் பராமரிப்பு நடவடிக்கைகளை பதிவு செய்வதற்கு முன் இன்றைய வருகை தொடக்க நேரத்தைப் பதிவு செய்யவும்.',
      'submit_start_today_session': 'சமர்ப்பித்து இன்றைய அமர்வைத் தொடங்கவும்',
      'submit_start_visit': 'சமர்ப்பித்து வருகையைத் தொடங்கவும்',
      'submit_resume_visit': 'சமர்ப்பித்து வருகையைத் தொடரவும்',
      'close_visit_session_title': 'வருகை அமர்வை மூடவா?',
      'close_visit_session_desc':
          'இந்த வருகை அமர்வை நிச்சயமாக மூட விரும்புகிறீர்களா? சமர்ப்பிக்கப்படாத தொடக்க நேரம் எதுவும் பதிவு செய்யப்படாது.',
      'close_visit_session_return_desc':
          'இந்த வருகை அமர்வை மூடிவிட்டு வருகைகள் பட்டியலுக்குத் திரும்ப விரும்புகிறீர்களா? சமர்ப்பிக்கப்படாத தொடக்க நேரம் பதிவு செய்யப்படாது.',
      'stay_in_session': 'அமர்வில் தொடரவும்',
      'exit_session': 'அமர்வை விட்டு வெளியேறு',
      'ai_voice_scribe': 'AI குரல் உதவியாளர்',
      'ai_voice_scribe_title': 'AI குரல் உதவியாளர்',
      'ai_voice_scribe_desc':
          'வருகைக் குறிப்புகளை ஒரு முறை பேசினால் வைட்டல்ஸ், பராமரிப்பு, மருந்துகள் தானாக நிரப்பப்படும்.',
      'speech_language': 'பேசும் மொழி:',
      'tap_mic_to_stop': 'பதிவை நிறுத்த தொடவும்',
      'tap_mic_to_speak': 'பேசத் தொடங்க தொடவும்',
      'live_transcript_label': 'பேசிய உரை / குறிப்புகள்:',
      'voice_scribe_hint':
          'உதாரணம்: நோயாளி BP 120/80, pulse 76, sugar 140. காலில் wound dressing sterile gauze வைத்து செய்தோம். Attender Lakshmi திருப்தி.',
      'analyzing_notes': 'AI மூலம் பகுப்பாய்வு செய்கிறது...',
      'extract_with_ai': 'AI மூலம் தகவலைப் பிரி',
      'apply_all_tabs': 'அனைத்து தாவல்களுக்கும் பொருத்து',
      'extracted_fields_preview': 'பிரித்தெடுக்கப்பட்ட விவரங்களின் முன்னோட்டம்',
      're_analyze': 'மீண்டும் பகுப்பாய்வு செய்',
      'ai_scribe_applied_success':
          'AI குரல் உதவியாளர் தகவல் அனைத்து தாவல்களிலும் பொருத்தப்பட்டது!',
      'starting': 'தொடங்குகிறது...',
      'search_select_patient': 'நோயாளியைத் தேர்ந்தெடுக்கவும்',
      'no_nurses_available': 'ஒதுக்குவதற்கு செவிலியர்கள் யாரும் இல்லை.',
      'no_matching_items_found': 'பொருந்தும் உருப்படிகள் எதுவும் கிடைக்கவில்லை',
      'no_results_found': 'முடிவுகள் எதுவும் காணப்படவில்லை',
      'add_item': '"{item}" சேர்க்கவும்',

      // Medicine, Procedure, Checklist & Vitals Localization
      'regular_badge': 'வழக்கமான மருந்து (Regular)',
      'stat_badge': 'அவசர தேவை (STAT)',
      'qty_label': 'அளவு (Qty)',
      'food_label': 'உணவு (Food)',
      'freq_label': 'முறை (Freq)',
      'duration_label': 'காலம் (Duration)',
      'daily_tablet_checklist':
          'தினசரி மாத்திரை சரிபார்ப்புப் பட்டியல் (Daily Tablet Checklist):',
      'days_plan': 'நாட்கள் திட்டம்',
      'prescribed_added': 'பரிந்துரைக்கப்பட்டது',
      'current_visit': 'தற்போதைய வருகை',
      'day': 'நாள்',
      'today_badge': 'இன்று (TODAY)',
      'locked_badge': 'பூட்டப்பட்டது (LOCKED)',
      'done_badge': 'நிறைவடைந்தது (DONE)',
      'procedure_label': 'செயல்முறை',
      'consumables_label': 'உபயோகப் பொருட்கள்',
      'charge_per_proc': 'செயல்முறை கட்டணம்',
      'total_charge': 'மொத்த கட்டணம்',
      'showing_entries': 'காட்டப்படுகிறது',
      'of_entries': 'இல்',
      'entries_text': 'பதிவுகள்',
      'other_personal_care_activities':
          'பிற தனிநபர் பராமரிப்பு & செவிலியர் பணிகள்',
      'other_personal_care_hint':
          'வடிகுழாய் பராமரிப்பு, படுக்கை குளியல் உதவி, வாய் சுகாதாரம், நிலை மாற்றம் போன்றவை...',
      'vitals_date_time': 'பதிவு செய்த தேதி & நேரம் (Date & Time)',
      'vitals_time_gap': 'நேர இடைவெளி (Time Gap)',
      'vitals_bp': 'இரத்த அழுத்தம் (BP mmHg)',
      'vitals_pulse': 'நாடித் துடிப்பு (Pulse bpm)',
      'vitals_temp': 'வெப்பநிலை (Temp °F)',
      'vitals_spo2': 'ஆக்சிஜன் (SpO₂ %)',
      'vitals_sugar': 'சர்க்கரை (Sugar mg/dL)',
      'vitals_weight': 'எடை (Weight kg)',
      'vitals_height': 'உயரம் (Height cm)',
      'initial_entry': 'ஆரம்ப பதிவு (Initial Entry)',

      // Home Visit Care History Labels
      'care_activities_logged': 'பராமரிப்பு நடவடிக்கைகள் மற்றும் கவனிப்புகள் பதிவு சேமிக்கப்பட்டது',
      'notes_prefix': 'குறிப்புகள்: ',
      'dressing_prefix': 'கட்டுப்போடுதல்: ',
      'nail_trimming_done_badge': '✓ நகம் வெட்டுதல் மற்றும் சுகாதார பராமரிப்பு செய்யப்பட்டது',
      'other_care_prefix': 'பிற பராமரிப்பு: ',

      // Home Visit Snackbar Messages
      'procedure_recorded_success': 'நடைமுறை வெற்றிகரமாக பதிவு சேமிக்கப்பட்டது',
      'procedure_updated_success': 'நடைமுறை வெற்றிகரமாக புதுப்பிக்கப்பட்டது',
      'failed_to_save_procedure': 'நடைமுறையை சேமிக்க முடியவில்லை',
      'medicine_updated_success': 'மருந்து வெற்றிகரமாக புதுப்பிக்கப்பட்டது',
      'medicine_recorded_success': 'மருந்து வெற்றிகரமாக பதிவு சேமிக்கப்பட்டது',
      'failed_to_save_medicine': 'மருந்துயை சேமிக்க முடியவில்லை',

      // Attender Verification Form
      'visit_care_feedback_label': 'வருகை மற்றும் பராமரிப்பு பின்னூட்டம் / குறிப்புகள்',
      'feedback_hint': 'பராமரிப்பாளர் பின்னூட்டம், நோயாளி நிலை, பராமரிப்பு குறிப்புகளை பேசவும் அல்லது தட்டச்சு செய்யவும்...',
      'attender_name_hint_full': 'முழுப்பெயர் (குறைந்தது 3, அதிகபட்சம் 30 எழுத்துகள்)',
      'attender_relation_hint': 'எ.கா. மகன், துணைவர், மகள்',
      'recorded_visit_feedback': 'பதிவு சேமிக்கப்பட்ட வருகை மற்றும் பராமரிப்பு பின்னூட்டம்',
      'draw_signature_hint_short': 'பராமரிப்பாளர் கையொப்பத்தை இங்கே வரையவும்',

      // Quick Feedback Chips
      'chip_patient_stable': 'நோயாளி சீராக மற்றும் ஆறுதலாக உள்ளார்',
      'chip_medication_on_time': 'மருந்து சரியான நேரத்தில் வழங்கப்பட்டது',
      'chip_vitals_normal': 'உயிரளவுகள் சரிபார்த்து இயல்பானவை',
      'chip_wound_dressing': 'கட்டுப்போடுதல் சுத்தமாக மாற்றப்பட்டது',
      'chip_attender_satisfied': 'பராமரிப்பாளர் வீட்டுப் பராமரிப்பில் திருப்தி பட்டார்',
      'chip_patient_diet': 'நோயாளிக்கு உணவு மற்றும் நீர்ச்சத்து ஆலோசனை வழங்கப்பட்டது',
      'chip_catheter_care': 'குழாய் மற்றும் சுகாதார பராமரிப்பு வழங்கப்பட்டது',

      'items_badge': 'உருப்படிகள் (Items)',
      'procedures_badge': 'செயல்முறைகள் (Procedures)',

      // Home Visit Care Form Validations
      'enter_bp_systolic_error':
          'தயவுசெய்து சிஸ்டாலிக் இரத்த அழுத்தத்தை உள்ளிடவும்',
      'systolic_bp_range_error':
          'சிஸ்டாலிக் BP 70 முதல் 250 mmHg வரை மட்டுமே இருக்க வேண்டும்',
      'enter_bp_diastolic_error':
          'தயவுசெய்து டயஸ்டாலிக் இரத்த அழுத்தத்தை உள்ளிடவும்',
      'diastolic_bp_range_error':
          'டயஸ்டாலிக் BP 40 முதல் 150 mmHg வரை மட்டுமே இருக்க வேண்டும்',
      'enter_pulse_rate_error': 'தயவுசெய்து நாடித் துடிப்பை உள்ளிடவும்',
      'pulse_rate_range_error':
          'நாடித் துடிப்பு 30 முதல் 250 bpm வரை மட்டுமே இருக்க வேண்டும்',
      'enter_temperature_error': 'தயவுசெய்து வெப்பநிலையை உள்ளிடவும்',
      'temperature_range_error':
          'வெப்பநிலை 90 முதல் 115 °F வரை மட்டுமே இருக்க வேண்டும்',
      'enter_spo2_error': 'தயவுசெய்து SpO2 அளவை உள்ளிடவும்',
      'spo2_range_error': 'SpO2 அளவு 50 முதல் 100% வரை மட்டுமே இருக்க வேண்டும்',
      'blood_sugar_range_error':
          'இரத்த சர்க்கரை அளவு 30 முதல் 600 mg/dL வரை மட்டுமே இருக்க வேண்டும்',
      'weight_range_error': 'எடை 1 முதல் 300 கிலோ வரை மட்டுமே இருக்க வேண்டும்',
      'height_range_error':
          'உயரம் 30 முதல் 250 செ.மீ வரை மட்டுமே இருக்க வேண்டும்',
      'field_mandatory': 'கட்டாயம்',
      'invalid_pulse': 'தவறான நாடித் துடிப்பு',
      'temp_range_short': '90-115 °F',
      'spo2_range_short': '50-100%',
      'sugar_range_short': '30-600 mg/dL',
      'weight_greater_zero': '> 0 கிலோ இருக்க வேண்டும்',
      'height_greater_zero': '> 0 செ.மீ இருக்க வேண்டும்',
      'systolic_bp_required_range': 'சிஸ்டாலிக் BP கட்டாயமாகும் (90-300 mmHg)',
      'diastolic_bp_required_range': 'டயஸ்டாலிக் BP கட்டாயமாகும் (50-180 mmHg)',
      'temperature_required_range': 'வெப்பநிலை கட்டாயமாகும் (90-115 °F)',
      'weight_required_range': 'எடை கட்டாயமாகும் (> 0 கிலோ)',
      'height_required_range': 'உயரம் கட்டாயமாகும் (> 0 செ.மீ)',
      'pulse_range_error_40_200': '40-200 bpm வரை இருக்க வேண்டும்',
      'spo2_range_error_70_100': '70-100% வரை இருக்க வேண்டும்',
      'sugar_range_error_30_600': '30-600 mg/dL வரை இருக்க வேண்டும்',
      'nursing_notes_max_500':
          'செவிலியர் குறிப்புகள் 500 எழுத்துகளுக்கு மிகாமல் இருக்க வேண்டும்',
      'notes_must_contain_letters':
          'குறிப்புகளில் எழுத்துகள் இருக்க வேண்டும்; எண்கள் அல்லது குறியீடுகள் மட்டுமே இருக்கக்கூடாது',
      'dressing_max_500':
          'கட்டுப்போடும் விவரங்கள் 500 எழுத்துகளுக்கு மிகாமல் இருக்க வேண்டும்',
      'dressing_must_contain_letters':
          'கட்டுப்போடும் விவரங்களில் எழுத்துகள் இருக்க வேண்டும்; எண்கள் அல்லது குறியீடுகள் மட்டுமே இருக்கக்கூடாது',
      'dressing_invalid_chars':
          'கட்டுப்போடும் விவரங்களில் செல்லாத சிறப்பு எழுத்துக்கள் உள்ளன',
      'nursing_notes_invalid_chars':
          'செவிலியர் குறிப்புகளில் செல்லாத சிறப்பு எழுத்துக்கள் உள்ளன',
      'personal_care_max_500':
          'பராமரிப்பு விவரங்கள் 500 எழுத்துகளுக்கு மிகாமல் இருக்க வேண்டும்',
      'personal_care_must_contain_letters':
          'பராமரிப்பு விவரங்களில் எழுத்துகள் இருக்க வேண்டும்; எண்கள் அல்லது குறியீடுகள் மட்டுமே இருக்கக்கூடாது',
      'personal_care_invalid_chars':
          'தனிநபர் பராமரிப்பு விவரங்களில் செல்லாத சிறப்பு எழுத்துக்கள் உள்ளன',
      'enter_at_least_one_care_activity':
          'தயவுசெய்து ஒரு செவிலியர் குறிப்பு, கட்டுப்போடுதல் அல்லது பராமரிப்புப் பணியை உள்ளிடவும்',
      'enter_custom_kit_name': 'கருவியின் பெயரை உள்ளிடவும்',
      'custom_kit_name_length':
          'கருவியின் பெயர் 3 முதல் 60 எழுத்துகளுக்குள் இருக்க வேண்டும்',
      'custom_kit_name_must_contain_letter':
          'கருவியின் பெயரில் குறைந்தபட்சம் ஒரு எழுத்து இருக்க வேண்டும்',
      'select_valid_kit_device':
          'பட்டியலிலிருந்து சரியான மருத்துவ கருவியைத் தேர்ந்தெடுக்கவும்',
      'select_valid_category': 'சரியான வகையைத் தேர்ந்தெடுக்கவும்',
      'quantity_bounds_error': 'எண்ணிக்கை 1 முதல் 999 வரை இருக்க வேண்டும்',
      'kit_item_already_added':
          '"{name}" ஏற்கனவே இந்த வருகையில் சேர்க்கப்பட்டுள்ளது. கீழே உள்ள உருப்படியைத் திருத்தவும் அல்லது நீக்கவும்.',
      'attender_name_min_chars':
          'பராமரிப்பாளர் பெயர் குறைந்தபட்சம் 3 எழுத்துகள் இருக்க வேண்டும்',
      'attender_relationship_required': 'பராமரிப்பாளர் உறவுமுறை கட்டாயமாகும்',
      'attender_signature_required':
          'வருகையை முடிக்க பராமரிப்பாளர் கையொப்பம் கட்டாயமாகும்.',
      'attender_name_hint': 'முழு பெயர் (குறைந்தது 3, அதிகபட்சம் 30 எழுத்துகள்)',
      'notes_max_250_chars':
          'குறிப்புகள் 250 எழுத்துகளுக்கு மிகாமல் இருக்க வேண்டும்',
      'notes_must_contain_alphabetical':
          'குறிப்புகளில் எழுத்துகள் இருக்க வேண்டும்',
      'nursing_care_saved_success':
          'செவிலியர் பராமரிப்பு விவரங்கள் வெற்றிகரமாக சேமிக்கப்பட்டது! படிவம் அழிக்கப்பட்டது.',
      'failed_to_save_nursing_care':
          'செவிலியர் பராமரிப்பு விவரங்களை சேமிக்க முடியவில்லை',
      'patient_vitals_recorded_success':
          'நோயாளி முக்கிய அளவீடுகள் வெற்றிகரமாக பதிவு செய்யப்பட்டன',
      'patient_vitals_updated_success':
          'நோயாளி முக்கிய அளவீடுகள் வெற்றிகரமாக புதுப்பிக்கப்பட்டன',
      'patient_record_added_success':
          'நோயாளி முக்கிய அளவீடு பதிவு வெற்றிகரமாக சேர்க்கப்பட்டது',
      'patient_vitals_added_success':
          'நோயாளி முக்கிய அளவீடுகள் வெற்றிகரமாக சேர்க்கப்பட்டன',
      'vitals_updated_success':
          'முக்கிய அளவீடுகள் வெற்றிகரமாக புதுப்பிக்கப்பட்டன',
      'vitals_entry_deleted_success':
          'முக்கிய அளவீடு பதிவு வெற்றிகரமாக நீக்கப்பட்டது',
      'failed_to_save_vitals':
          'முக்கிய அளவீடுகளை சேமிக்க முடியவில்லை',
      'failed_to_record_vitals':
          'முக்கிய அளவீடுகளை பதிவு செய்ய முடியவில்லை',
      'vitals_slot_updated_success':
          '{slot} நேரத்திற்கான முக்கிய அளவீடுகள் வெற்றிகரமாக புதுப்பிக்கப்பட்டன!',
      'vitals_slot_recorded_success':
          '{slot} நேரத்திற்கான முக்கிய அளவீடுகள் வெற்றிகரமாக பதிவு செய்யப்பட்டன!',
      'delete_vitals_entry_title': 'முக்கிய அளவீடு பதிவை நீக்கு',
      'confirm_delete_vitals_msg': 'பதிவு செய்யப்பட்ட இந்த முக்கிய அளவீடு பதிவை நிச்சயமாக நீக்க விரும்புகிறீர்களா?',
      'update_slot_vitals_btn': '{slot} முக்கிய அளவீடுகளை புதுப்பி',
      'save_slot_vitals_btn': '{slot} முக்கிய அளவீடுகளை சேமி',
      'record_vitals_slot_title': 'முக்கிய அளவீடுகளை பதிவு செய் — {slot} நேரம்',
      'vitals_schedule_settings_title': 'முக்கிய அளவீடுகள் அட்டவணை அமைப்புகளை உள்ளமைக்கவும்',
      'vitals_schedule_settings_desc': 'கண்காணிப்பு சாளரம் மற்றும் முக்கிய அளவீடுகள் சமர்ப்பிப்புகளுக்கு இடையிலான குறைந்தபட்ச இடைவெளியை வரையறுக்கவும்:',
      'attender_name_min_valid':
          'சரியான பராமரிப்பாளர் பெயரை உள்ளிடவும் (குறைந்தது 3 எழுத்துகள்).',
      'attender_name_full_min_valid':
          'பராமரிப்பாளர் முழு பெயரை உள்ளிடவும் (குறைந்தது 3 எழுத்துகள்).',
      'attender_relationship_specify':
          'பராமரிப்பாளரின் உறவுமுறையை குறிப்பிடவும்.',
      'kit_device_added_success':
          'கிட் பொருள் / மருத்துவ கருவி வெற்றிகரமாக சேர்க்கப்பட்டது',
      'failed_to_add_kit_item':
          'கிட் பொருளை சேர்க்க முடியவில்லை',
      'no_kit_items_added':
          'இதுவரை கிட் பொருள் அல்லது மருத்துவ கருவி எதுவும் சேர்க்கப்படவில்லை.',
      'no_kit_items_kit_tab':
          'கிட் & கருவிகள் தாவில் எதுவும் சேர்க்கப்படவில்லை.',
      'custom_kit_item_label': 'தனிப்பயன் கிட் பொருள் பெயர்',
      'custom_kit_device_hint':
          'தனிப்பயன் கிட் பொருள் / கருவி பெயரை உள்ளிடவும் *',
      'custom_kit_name_hint':
          'தனிப்பயன் கிட் பொருள் பெயரை உள்ளிடவும் *',
      'remove_kit_item': 'கிட் பொருளை நீக்கு',
      'entries_count': '{count} பதிவு(கள்)',
      'select_valid_option':
          'பட்டியலிலிருந்து சரியான விருப்பத்தைத் தேர்ஂதெடுக்கவும்',
      'select_add_devices_subtitle':
          'மேலே உள்ள படிவத்தை பயன்படுத்தி கருவிகளை தேர்ந்தெடுத்து சேர்க்கவும்.',
      'remove_kit_item_confirm':
          '"{name}" அழிக்க விரும்புகிறீர்களா?',

      // Nurse Module Localization
      'invalid_file_format_cert':
          'தவறான கோப்பு வடிவம். PDF, JPG, JPEG, மற்றும் PNG கோப்புகள் மட்டுமே அனுமதிக்கப்படும்.',
      'file_exceeds_5mb':
          'கோப்பு 5MB வரம்பை தாண்டியுள்ளது. சிறிய கோப்பைத் தேர்ந்தெடுக்கவும்.',
      'bio_must_contain_letters':
          'சுயவிவரம்/பணி சுருக்கத்தில் கட்டாயம் எழுத்துக்கள் இருக்க வேண்டும், எண்கள் அல்லது குறியீடுகள் மட்டுமே இருக்கக்கூடாது.',
      'special_chars_not_allowed': 'சிறப்பு குறியீடுகள் அனுமதிக்கப்படாது',
      'special_chars_not_allowed_bio':
          'சுயவிவரம்/பணி சுருக்கத்தில் சிறப்பு குறியீடுகள் அனுமதிக்கப்படாது.',
      'bio_max_chars':
          'சுயவிவரம்/பணி சுருக்கம் 255 எழுத்துக்களுக்கு மேல் இருக்கக்கூடாது.',
      'qualification_max_chars':
          'கல்வித்தகுதி 30 எழுத்துக்களுக்கு மிகாமல் இருக்க வேண்டும்.',
      'qualification_must_contain_letters':
          'கல்வித்தகுதி சரியான எழுத்துக்களைக் கொண்டிருக்க வேண்டும்.',
      'handover_acknowledged_success':
          'பொறுப்பு ஒப்படைப்பு வெற்றிகரமாக ஏற்றுக்கொள்ளப்பட்டது',
      'error_acknowledging_handover':
          'பொறுப்பு ஒப்படைப்பை ஏற்றுக்கொள்வதில் பிழை',
      'patient_marked_waiting': 'காத்திருப்போர் பட்டியலில் சேர்க்கப்பட்டார் ✓',
      'cancel_appointment': 'முன்பதிவை ரத்து செய்',
      'cancel_appointment_confirm':
          'இந்த நோயாளிக்கான முன்பதிவை ரத்து செய்ய விரும்புகிறீர்களா:',
      'reason_for_cancellation': 'ரத்து செய்வதற்கான காரணம் *',
      'cancel_reason_hint':
          'உ.ம். அவசர சூழ்நிலை காரணமாக நோயாளி ரத்து செய்யக் கோரினார்',
      'enter_cancellation_reason':
          'தயவுசெய்து ரத்து செய்வதற்கான காரணத்தை உள்ளிடவும்',
      'reason_min_3_chars':
          'காரணம் குறைந்தது 3 எழுத்துக்களைக் கொண்டிருக்க வேண்டும்',
      'reason_max_200_chars':
          'காரணம் 200 எழுத்துக்களுக்கு மிகாமல் இருக்க வேண்டும்',
      'reason_must_contain_letters':
          'காரணத்தில் கட்டாயம் எழுத்துக்கள் இருக்க வேண்டும்',
      'keep_appointment': 'முன்பதிவைத் தக்கவைக்க',
      'appointment_cancelled_success': 'ரத்து செய்யப்பட்டது ✓',
      'vitals_future_disabled':
          'எதிர்கால முன்பதிவுகளுக்கு உயிரளவுகள் பதிவு முடக்கப்பட்டுள்ளது.',
      'capture_vitals': 'உயிரளவுகளைப் பதிவு செய்க',
      'blood_pressure_label': 'இரத்த அழுத்தம் (BP mmHg)',
      'systolic': 'சிஸ்டாலிக்',
      'diastolic': 'டயஸ்டாலிக்',
      'enter_bp_systolic': 'தயவுசெய்து சிஸ்டாலிக் இரத்த அழுத்தத்தை உள்ளிடவும்',
      'enter_a_number': 'எண்ணை உள்ளிடவும்',
      'cannot_be_zero': '0 ஆக இருக்கக்கூடாது',
      'bp_systolic_range':
          'சிஸ்டாலிக் BP 90 முதல் 300 mmHg வரை மட்டுமே இருக்க வேண்டும்',
      'enter_bp_diastolic': 'தயவுசெய்து டயஸ்டாலிக் இரத்த அழுத்தத்தை உள்ளிடவும்',
      'bp_diastolic_range':
          'டயஸ்டாலிக் BP 50 முதல் 180 mmHg வரை மட்டுமே இருக்க வேண்டும்',
      'sugar_level_label': 'சர்க்கரை அளவு (Sugar mg/dL)',
      'enter_sugar_level': 'தயவுசெய்து சர்க்கரை அளவை உள்ளிடவும்',
      'sugar_range':
          'சர்க்கரை அளவு 30 முதல் 600 mg/dL வரை மட்டுமே இருக்க வேண்டும்',
      'temperature_label': 'வெப்பநிலை (Temp °F)',
      'enter_temperature': 'தயவுசெய்து வெப்பநிலையை உள்ளிடவும்',
      'temperature_range':
          'வெப்பநிலை 90 முதல் 115 °F வரை மட்டுமே இருக்க வேண்டும்',
      'chief_complaint': 'முக்கிய அறிகுறி / பாதிப்பு',
      'chief_complaint_hint':
          'அறிகுறிகள் அல்லது வருகைக்கான காரணத்தை விவரிக்கவும்...',
      'save_vitals': 'உயிரளவுகளைச் சேமிக்க',
      'vitals_saved_triaged':
          'உயிரளவுகள் சேமிக்கப்பட்டு நோயாளி வகைப்படுத்தப்பட்டார் ✓',
      'register_walk_in': 'நேரடி வருகை நோயாளி பதிவு',
      'please_select_patient': 'தயவுசெய்து நோயாளியைத் தேர்ந்தெடுக்கவும்',
      'assign_doctor_label': 'மருத்துவரை ஒதுக்கவும்',
      'select_doctor_hint': 'மருத்துவரைத் தேர்ந்தெடுக்கவும்...',
      'please_select_doctor': 'தயவுசெய்து மருத்துவரைத் தேர்ந்தெடுக்கவும்',
      'available_time_slots_today': 'இன்றைய நேரம் ஒதுக்கீடுகள்',
      'no_slots_available_today':
          'இன்று இந்த மருத்துவருக்கு நேர ஒதுக்கீடுகள் இல்லை.',
      'please_select_time_slot':
          'தயவுசெய்து நேர ஒதுக்கீட்டைத் தேர்ந்தெடுக்கவும்',
      'patient_intake_vitals': 'நோயாளியின் தொடக்க உயிரளவுகள்',
      'walk_in_registered_waiting':
          'நேரடி வருகை பதிவு செய்யப்பட்டு காத்திருப்புப் பட்டியலில் சேர்க்கப்பட்டது!',
      'register_and_add_to_queue': 'பதிவு செய்து வரிசையில் சேர்க்க',

      // Patient Registration Validation Errors
      'please_enter_emergency_contact_name': 'அவசர தொடர்பு பெயரை உள்ளிடவும்',
      'emergency_contact_name_max_chars':
          'அவசர தொடர்பு பெயர் 60 எழுத்துக்களுக்கு மிகாமல் இருக்க வேண்டும்',
      'please_enter_relation': 'உறவை உள்ளிடவும்',
      'relation_max_chars': 'உறவு 20 எழுத்துக்களுக்கு மிகாமல் இருக்க வேண்டும்',
      'please_enter_emergency_mobile': 'அவசர தொடர்பு அலைபேசி எண்ணை உள்ளிடவும்',
      'emergency_mobile_start_digit':
          'அவசர அலைபேசி எண் 6, 7, 8 அல்லது 9 இல் தொடங்க வேண்டும்',
      'emergency_mobile_exact_10_digits':
          'அவசர அலைபேசி எண் சரியாக 10 இலக்கங்களாக இருக்க வேண்டும்',
      'please_enter_address_1': 'முகவரி வரி 1 ஐ உள்ளிடவும்',
      'address_1_invalid_chars':
          'முகவரி வரி 1 இல் தவறான சிறப்பு குறியீடுகள் உள்ளன',
      'address_1_max_chars':
          'முகவரி வரி 1 150 எழுத்துக்களுக்கு மிகாமல் இருக்க வேண்டும்',
      'address_2_invalid_chars':
          'முகவரி வரி 2 இல் தவறான சிறப்பு குறியீடுகள் உள்ளன',
      'address_2_max_chars':
          'முகவரி வரி 2 120 எழுத்துக்களுக்கு மிகாமல் இருக்க வேண்டும்',
      'please_select_district': 'சரியான மாவட்டத்தைத் தேர்ந்தெடுக்கவும்',
      'please_enter_pincode': 'அஞ்சல் குறியீட்டை உள்ளிடவும்',
      'pincode_exact_6_digits':
          'அஞ்சல் குறியீடு சரியாக 6 இலக்கங்களாக இருக்க வேண்டும்',
      'pincode_valid_tamilnadu_6':
          'சரியான தமிழ்நாடு அஞ்சல் குறியீட்டை உள்ளிடவும் (6 இல் தொடங்க வேண்டும்)',
      'pincode_valid_tamilnadu_60_64':
          'சரியான தமிழ்நாடு அஞ்சல் குறியீட்டை உள்ளிடவும் (60-64 இல் தொடங்க வேண்டும்)',
      'height_valid_number': 'உயரம் சரியான எண்ணாக இருக்க வேண்டும்',
      'height_greater_than_0': 'உயரம் 0 ஐ விட அதிகமாக இருக்க வேண்டும்',
      'height_between_30_300': 'உயரம் 30 முதல் 300 செ.மீ வரை இருக்க வேண்டும்',
      'weight_valid_number': 'எடை சரியான எண்ணாக இருக்க வேண்டும்',
      'weight_greater_than_0': 'எடை 0 ஐ விட அதிகமாக இருக்க வேண்டும்',
      'weight_between_05_500': 'எடை 0.5 முதல் 500 கிலோ வரை இருக்க வேண்டும்',
      'systolic_integer': 'சிஸ்டாலிக் BP முழு எண்ணாக இருக்க வேண்டும்',
      'systolic_cannot_be_zero': 'சிஸ்டாலிக் BP 0 ஆக இருக்கக்கூடாது',
      'diastolic_integer': 'டயஸ்டாலிக் BP முழு எண்ணாக இருக்க வேண்டும்',
      'diastolic_cannot_be_zero': 'டயஸ்டாலிக் BP 0 ஆக இருக்கக்கூடாது',
      'sugar_number': 'சர்க்கரை அளவு எண்ணாக இருக்க வேண்டும்',
      'sugar_cannot_be_zero': 'சர்க்கரை அளவு 0 ஆக இருக்கக்கூடாது',
      'temp_number': 'வெப்பநிலை எண்ணாக இருக்க வேண்டும்',
      'temp_cannot_be_zero': 'வெப்பநிலை 0 ஆக இருக்கக்கூடாது',
      'please_select_blood_group': 'சரியான இரத்த வகையைத் தேர்ந்தெடுக்கவும்',
      'must_contain_alphabetic': 'கட்டாயம் எழுத்துக்களைக் கொண்டிருக்க வேண்டும்',
      'contains_invalid_special_chars':
          'தவறான சிறப்பு குறியீடுகளைக் கொண்டுள்ளது',
      'only_letters_spaces_hyphens':
          'எழுத்துக்கள், இடைவெளிகள் மற்றும் ஹைபன்கள் (-) மட்டுமே அனுமதிக்கப்படும்',
      'please_select_smoking_status':
          'பட்டியலிலிருந்து சரியான புகைபிடிக்கும் நிலையைத் தேர்ந்தெடுக்கவும்',
      'please_select_alcohol_status':
          'பட்டியலிலிருந்து சரியான மதுபான நிலையைத் தேர்ந்தெடுக்கவும்',

      // Patient Insights
      'interview_for': 'நேர்காணல்:',
      'save_insights': 'நுண்ணறிவைச் சேமி',
      'loading_patient_insights': 'நோயாளி நுண்ணறிவுகளை ஏற்றுகிறது...',
      'questions_to_ask': 'கேட்க வேண்டிய கேள்விகள்',
      'answer_label': 'பதில்',
      'patient_response_hint': 'நோயாளியின் பதிலை இங்கே உள்ளிடவும்...',
      'data_captured': 'பதிவு செய்யப்படும் தரவு',
      'why_we_ask': 'நாம் ஏன் கேட்கிறோம்',
      'max_length_250': 'அதிகபட்ச நீளம் 250 எழுத்துகள்',
      'insights_correct_invalid':
          'சேமிப்பதற்கு முன் தவறான பதிவுகளைத் திருத்தவும்.',
      'insights_must_contain_alpha':
          'பதிலளிக்கப்பட்ட அனைத்து கேள்விகளிலும் எழுத்துகள் இருக்க வேண்டும்.',
      'insights_invalid_chars': 'பதில்களில் தவறான சிறப்பு எழுத்துகள் உள்ளன.',
      'insights_max_length':
          'பதில்கள் 250 எழுத்துகளுக்கு மிகாமல் இருக்க வேண்டும்.',
      'insights_answer_at_least_one':
          'சேமிப்பதற்கு முன் குறைந்தது ஒரு கேள்விக்காவது பதிலளிக்கவும்.',
      'insights_saved_success':
          'நோயாளி நுண்ணறிவுகள் வெற்றிகரமாகச் சேமிக்கப்பட்டன!',
      'insights_save_error': 'நுண்ணறிவுகளைச் சேமிப்பதில் பிழை:',

      // Patient Form Placeholders
      'enter_height_cm': 'உயரத்தை உள்ளிடவும் (செ.மீ)',
      'enter_weight_kg': 'எடையை உள்ளிடவும் (கிலோ)',
      'enter_systolic_hint': 'சிஸ்டாலிக் இரத்த அழுத்தத்தை உள்ளிடவும்',
      'enter_diastolic_hint': 'டயஸ்டாலிக் இரத்த அழுத்தத்தை உள்ளிடவும்',
      'enter_sugar_level_hint': 'சர்க்கரை அளவை உள்ளிடவும்',
      'enter_temperature_hint': 'உடல் வெப்பநிலையை உள்ளிடவும்',
      'enter_allergies': 'ஒவ்வாமைகளை உள்ளிடவும்',
      'enter_pre_existing_conditions': 'முந்தைய நோய்களை உள்ளிடவும்',
      'describe_health_complaints_hint':
          'தற்போதைய உடல்நலக் குறைபாடுகளை விவரிக்கவும்...',
      'previous_medical_history_hint':
          'முந்தைய நோய்கள், அறுவை சிகிச்சைகள், மருந்துகள்...',
      'enter_occupation': 'தொழிலை உள்ளிடவும்',
      'enter_physical_activities': 'உடற்பயிற்சி / செயல்பாடுகளை உள்ளிடவும்',
      'dietary_preferences_hint':
          'உணவு விருப்பங்கள் மற்றும் உண்ணும் பழக்கவழக்கங்கள்...',
      'select_status': 'நிலையைத் தேர்ந்தெடுக்கவும்',
      'select_frequency': 'அளவைத் தேர்ந்தெடுக்கவும்',
      'describe_daily_physical_activities_hint':
          'தினசரி உடற்பயிற்சி செயல்பாடுகளை விவரிக்கவும்...',
      'dob_hint': 'தே/மா/ஆண்டு (dd/mm/yyyy)',
      'start_new_consultation': 'புதிய ஆலோசனையைத் தொடங்கு',
      'edit_consultation': 'ஆலோசனையைத் திருத்து',
      'refresh_timeline': 'காலவரிசையைப் புதுப்பி',
      'refresh_home_visits': 'வீட்டுப் பராமரிப்புப் பதிவுகளைப் புதுப்பி',
      'no_consultations_recorded': 'ஆலோசனைகள் எதுவும் பதிவு செய்யப்படவில்லை',
      'date_and_time_header': 'தேதி & நேரம்',
      'consultation_details_header': 'ஆலோசனை விவரங்கள்',
      'problem_label': 'பிரச்சினை',
      'leading_questions_label': 'முக்கிய கேள்விகள்',
      'history_label': 'வரலாறு',
      'examination_label': 'பரிசோதனை',
      'family_history_label': 'குடும்ப வரலாறு',
      'social_history_label': 'சமூக வரலாறு',
      'allergies_label': 'ஒவ்வாமைகள்',
      'procedure_label_grid': 'சிகிச்சை முறை',
      'diagnosis_word': 'நோய் கண்டறிதல்',
      'plan_label': 'திட்டம்',
      'medications_label': 'மருந்துகள்',
      'lab_tests_label': 'ஆய்வக சோதனைகள்',
      'referral_label': 'பரிந்துரை',
      'documents_label': 'ஆவணங்கள்',
      'comments_label': 'கருத்துகள்',
      'to_doctor_label': 'மருத்துவருக்கு:',
      'dept_label': 'துறை:',
      'notes_colon': 'குறிப்புகள்:',
      'doctor_word': 'மருத்துவர்',
      'complaint_word': 'புகார்',
      'prescription_word': 'மருந்துச் சீட்டு',
      'nurse_label_prefix': 'செவிலியர்:',
      'start_time_label': 'தொடக்க நேரம்:',
      'end_time_label': 'முடிவு நேரம்:',

      // Pagination & Active Visit Modal
      'rows_per_page': 'பக்கத்திற்கு வரிகள்:',
      'rows': 'வரிகள்:',
      'showing': 'காட்டப்படுகிறது',
      'page': 'பக்கம்',
      'of': '/',
      'entries': 'பதிவுகள்',
      'visits': 'வருகைகள்',
      'active_visit_in_progress': 'செயலில் உள்ள வீட்டு வருகை',
      'active_visit_desc':
          'தற்போது உங்களிடம் ஒரு செயலில் உள்ள வீட்டு வருகை உள்ளது. ஒரே நேரத்தில் பல வருகைகளைச் செயல்படுத்த முடியாது.',
      'visit_number': 'வருகை எண்',
      'started_at': 'தொடங்கிய நேரம்',
      'active_visit_note':
          'மற்றொரு அமர்வைத் தொடங்குவதற்கு முன், உங்கள் தற்போதைய வருகையை முடிக்கவும் அல்லது மீண்டும் தொடரவும்.',
      'dismiss': 'விலக்கு',
      'resume_active_visit': 'செயலில் உள்ள வருகையைத் தொடரவும்',
      'exit_to_visits_list': 'வருகைகள் பட்டியலுக்குச் செல்லவும்',
    },
  };

  static final Map<String, String> _medicineTamilMap = {
    'amlodipine 5mg': 'அம்லோடிபைன் 5மி.கி (Amlodipine 5mg)',
    'amlodipine': 'அம்லோடிபைன் (Amlodipine)',
    'paracetamol 500mg': 'பாராசிட்டமால் 500மி.கி (Paracetamol 500mg)',
    'paracetamol': 'பாராசிட்டமால் (Paracetamol)',
    'amoxicillin 250mg': 'அமாக்சிசிலின் 250மி.கி (Amoxicillin 250mg)',
    'amoxicillin 500mg': 'அமாக்சிசிலின் 500மி.கி (Amoxicillin 500mg)',
    'amoxicillin': 'அமாக்சிசிலின் (Amoxicillin)',
    'ibuprofen 400mg': 'இபுபுரூஃபன் 400மி.கி (Ibuprofen 400mg)',
    'ibuprofen': 'இபுபுரூஃபன் (Ibuprofen)',
    'metformin 500mg': 'மெட்ஃபோர்மின் 500மி.கி (Metformin 500mg)',
    'metformin': 'மெட்ஃபோர்மின் (Metformin)',
    'omeprazole 20mg': 'ஒமேப்ரசோல் 20மி.கி (Omeprazole 20mg)',
    'omeprazole': 'ஒமேப்ரசோல் (Omeprazole)',
    'atorvastatin 10mg': 'அடோர்வாஸ்டாடின் 10மி.கி (Atorvastatin 10mg)',
    'atorvastatin': 'அடோர்வாஸ்டாடின் (Atorvastatin)',
    'ciprofloxacin 500mg': 'சிப்ரோஃப்ளோக்சாசின் 500மி.கி (Ciprofloxacin 500mg)',
    'ciprofloxacin': 'சிப்ரோஃப்ளோக்சாசின் (Ciprofloxacin)',
    'metronidazole 400mg': 'மெட்ரானிடசோல் 400மி.கி (Metronidazole 400mg)',
    'metronidazole': 'மெட்ரானிடசோல் (Metronidazole)',
    'ranitidine 150mg': 'ரனிடிடின் 150மி.கி (Ranitidine 150mg)',
    'ranitidine': 'ரனிடிடின் (Ranitidine)',
    'diclofenac 50mg': 'டைக்ளோஃபெனாக் 50மி.கி (Diclofenac 50mg)',
    'diclofenac': 'டைக்ளோஃபெனாக் (Diclofenac)',
    'cetirizine 10mg': 'செட்டிரிசைன் 10மி.கி (Cetirizine 10mg)',
    'cetirizine': 'செட்டிரிசைன் (Cetirizine)',
    'azithromycin 500mg': 'அசித்ரோமைசின் 500மி.கி (Azithromycin 500mg)',
    'azithromycin': 'அசித்ரோமைசின் (Azithromycin)',
    'losartan 50mg': 'லோசார்டன் 50மி.கி (Losartan 50mg)',
    'losartan': 'லோசார்டன் (Losartan)',
    'pantoprazole 40mg': 'பான்டோபிரசோல் 40மி.கி (Pantoprazole 40mg)',
    'pantoprazole': 'பான்டோபிரசோல் (Pantoprazole)',
    'dexamethasone 4mg': 'டெக்சாமெதாசோன் 4மி.கி (Dexamethasone 4mg)',
    'dexamethasone': 'டெக்சாமெதாசோன் (Dexamethasone)',
    'tramadol 50mg': 'ட்ரமடால் 50மி.கி (Tramadol 50mg)',
    'tramadol': 'ட்ரமடால் (Tramadol)',
    'normal saline 0.9% 500ml': 'நார்மல் சலைன் 0.9% 500ml (Normal Saline)',
    'normal saline': 'நார்மல் சலைன் (Normal Saline)',
    'aspirin 75mg': 'ஆஸ்பிரின் 75மி.கி (Aspirin 75mg)',
    'aspirin': 'ஆஸ்பிரின் (Aspirin)',
    'insulin': 'இன்சுலின் (Insulin)',
  };

  static final Map<String, String> _procedureTamilMap = {
    'iv fluid administration':
        'நரம்பு வழி திரவம் செலுத்துதல் (IV Fluid Administration)',
    'diaper change': 'டயப்பர் மாற்றம் (Diaper Change)',
    'wound dressing': 'காயம் கட்டுதல் (Wound Dressing)',
    'injection': 'ஊசி போடுதல் (Injection)',
    'catheter care': 'வடிகுழாய் பராமரிப்பு (Catheter Care)',
    'nebulization': 'நெபுலைசேஷன் (Nebulization)',
    'suture removal': 'தையல் அகற்றுதல் (Suture Removal)',
    'blood sugar test': 'இரத்த சர்க்கரை பரிசோதனை (Blood Sugar Test)',
    'grbs test': 'இரத்த சர்க்கரை பரிசோதனை (GRBS Test)',
    'ecg recording': 'ஈசிஜி பதிவு (ECG Recording)',
    'vital signs monitoring': 'உயிரளவுகள் கண்காணிப்பு (Vitals Monitoring)',
    'nail trimming': 'நகங்களை வெட்டுதல் (Nail Trimming)',
    'bed bath': 'படுக்கை குளியல் உதவி (Bed Bath)',
    'oral hygiene': 'வாய் சுகாதாரம் (Oral Hygiene)',
    'position changing': 'நிலை மாற்றம் (Position Changing)',
    'ryles tube insertion': 'ரைல்ஸ் குழாய் பொருத்துதல் (Ryles Tube Insertion)',
    'enema administration': 'எனிமா செலுத்துதல் (Enema Administration)',
    'tracheostomy care': 'மூச்சுக்குழாய் பராமரிப்பு (Tracheostomy Care)',
    'dressing charge (small)':
        'டிரஸ்ஸிங் கட்டணம் (சிறியது) (Dressing Charge - Small)',
    'dressing charge (large)':
        'டிரஸ்ஸிங் கட்டணம் (பெரியது) (Dressing Charge - Large)',
    'dressing charge': 'டிரஸ்ஸிங் கட்டணம் (Dressing Charge)',
    'injection fee': 'ஊசி போடும் கட்டணம் (Injection Fee)',
    'injection charges': 'ஊசி போடும் கட்டணம் (Injection Charges)',
    'iv infusion charges': 'நரம்பு வழி திரவ கட்டணம் (IV Infusion Charges)',
    'iv infusion charge': 'நரம்பு வழி திரவ கட்டணம் (IV Infusion Charge)',
    'iv infusion': 'நரம்பு வழி உட்செலுத்துதல் (IV Infusion)',
    'registration fee': 'பதிவுக் கட்டணம் (Registration Fee)',
    'registration charges': 'பதிவுக் கட்டணம் (Registration Charges)',
    'general consultation': 'பொது மருத்துவ ஆலோசனை (General Consultation)',
    'specialist consultation':
        'சிறப்பு மருத்துவ ஆலோசனை (Specialist Consultation)',
    'general ward bed charge':
        'பொது வார்டு படுக்கை கட்டணம் (General Ward Bed Charge)',
    'semi-private ward bed charge':
        'அரை பிரத்தியேக வார்டு கட்டணம் (Semi-Private Ward Bed Charge)',
    'private ward bed charge':
        'தனி அறை படுக்கை கட்டணம் (Private Ward Bed Charge)',
    'icu ward bed charge': 'தீவிர சிகிச்சை பிரிவு கட்டணம் (ICU Bed Charge)',
    'doctor ip visit charge':
        'மருத்துவர் உள்நோயாளி வருகை கட்டணம் (Doctor IP Visit Charge)',
    'nursing charge': 'செவிலியர் பராமரிப்பு கட்டணம் (Nursing Charge)',
    'nursing fee': 'செவிலியர் பராமரிப்பு கட்டணம் (Nursing Fee)',
  };

  static final Map<String, String> _consumableTamilMap = {
    'iv cannula 20g': 'ஐவி கேனுலா 20G (IV Cannula 20G)',
    'iv cannula': 'ஐவி கேனுலா (IV Cannula)',
    'adhesive tape': 'ஒட்டும் டேப் (Adhesive Tape)',
    'alcohol swab': 'ஆல்கஹால் ஸ்வாப் (Alcohol Swab)',
    'sterile bandage': 'சுத்தமான பேண்டேஜ் (Sterile Bandage)',
    'sterile gauze': 'ஸ்டெரைல் காஸ் (Sterile Gauze)',
    'syringe 5ml': 'ஊசி குழாய் 5ml (Syringe 5ml)',
    'syringe 2ml': 'ஊசி குழாய் 2ml (Syringe 2ml)',
    'syringe 10ml': 'ஊசி குழாய் 10ml (Syringe 10ml)',
    'cotton roll 100g': 'பஞ்சு சுருள் 100g (Cotton Roll)',
    'cotton roll': 'பஞ்சு சுருள் (Cotton Roll)',
    'surgical gloves (pair)': 'கையுறைகள் (Surgical Gloves)',
    'surgical gloves (large)': 'கையுறைகள் (பெரியது)',
    'surgical gloves': 'கையுறைகள் (Surgical Gloves)',
    'gloves': 'கையுறைகள் (Gloves)',
    'antiseptic solution 100ml': 'கிருமிநாசினி திரவம் 100ml (Antiseptic)',
    'antiseptic solution': 'கிருமிநாசினி திரவம் (Antiseptic Solution)',
    'gauge swab 10x10cm': 'காஸ் துணி 10x10cm (Gauze Swab)',
    'gauge swab': 'காஸ் துணி (Gauze Swab)',
    'gauze': 'காஸ் துணி (Gauze)',
    'face mask (n95)': 'முகக்கவசம் N95 (Face Mask)',
    'face mask': 'முகக்கவசம் (Face Mask)',
    'diaper': 'டயப்பர் (Diaper)',
    'disposable sheet': 'விரிப்பு (Disposable Sheet)',
    'dressing pad': 'டிரஸ்ஸிங் பேட் (Dressing Pad)',
    'infusion set': 'ஐவி செட் (IV Infusion Set)',
    'normal saline': 'நார்மல் சலைன் (Normal Saline)',
    'dressing charge (small)':
        'டிரஸ்ஸிங் கட்டணம் (சிறியது) (Dressing Charge - Small)',
    'dressing charge (large)':
        'டிரஸ்ஸிங் கட்டணம் (பெரியது) (Dressing Charge - Large)',
    'dressing charge': 'டிரஸ்ஸிங் கட்டணம் (Dressing Charge)',
    'injection fee': 'ஊசி போடும் கட்டணம் (Injection Fee)',
    'injection charges': 'ஊசி போடும் கட்டணம் (Injection Charges)',
    'iv infusion charges': 'நரம்பு வழி திரவ கட்டணம் (IV Infusion Charges)',
    'iv infusion charge': 'நரம்பு வழி திரவ கட்டணம் (IV Infusion Charge)',
    'iv infusion': 'நரம்பு வழி உட்செலுத்துதல் (IV Infusion)',
    'registration fee': 'பதிவுக் கட்டணம் (Registration Fee)',
    'registration charges': 'பதிவுக் கட்டணம் (Registration Charges)',
    'general consultation': 'பொது மருத்துவ ஆலோசனை (General Consultation)',
    'specialist consultation':
        'சிறப்பு மருத்துவ ஆலோசனை (Specialist Consultation)',
    'general ward bed charge':
        'பொது வார்டு படுக்கை கட்டணம் (General Ward Bed Charge)',
    'semi-private ward bed charge':
        'அரை பிரத்தியேக வார்டு கட்டணம் (Semi-Private Ward Bed Charge)',
    'private ward bed charge':
        'தனி அறை படுக்கை கட்டணம் (Private Ward Bed Charge)',
    'icu ward bed charge': 'தீவிர சிகிச்சை பிரிவு கட்டணம் (ICU Bed Charge)',
    'doctor ip visit charge':
        'மருத்துவர் உள்நோயாளி வருகை கட்டணம் (Doctor IP Visit Charge)',
    'nursing charge': 'செவிலியர் பராமரிப்பு கட்டணம் (Nursing Charge)',
    'nursing fee': 'செவிலியர் பராமரிப்பு கட்டணம் (Nursing Fee)',
  };

  String translate(
    String key, {
    String? fallback,
    Map<String, String>? params,
  }) {
    final langCode = locale.languageCode;
    String result;
    if (_localizedValues.containsKey(langCode) &&
        _localizedValues[langCode]!.containsKey(key)) {
      result = _localizedValues[langCode]![key]!;
    } else if (_localizedValues['en']!.containsKey(key)) {
      result = _localizedValues['en']![key]!;
    } else {
      result = fallback ?? key;
    }
    if (params != null && params.isNotEmpty) {
      params.forEach((paramKey, value) {
        result = result.replaceAll('{$paramKey}', value);
      });
    }
    return result;
  }

  String translateMedicine(String name) {
    if (locale.languageCode != 'ta') return name;
    final key = name.trim().toLowerCase();
    if (_medicineTamilMap.containsKey(key)) {
      return _medicineTamilMap[key]!;
    }
    for (var entry in _medicineTamilMap.entries) {
      if (key == entry.key || key.startsWith(entry.key)) {
        return entry.value;
      }
    }
    return name;
  }

  String translateProcedure(String name) {
    if (locale.languageCode != 'ta') return name;
    final key = name.trim().toLowerCase();
    if (_procedureTamilMap.containsKey(key)) {
      return _procedureTamilMap[key]!;
    }
    for (var entry in _procedureTamilMap.entries) {
      if (key == entry.key || key.startsWith(entry.key)) {
        return entry.value;
      }
    }
    if (_consumableTamilMap.containsKey(key)) {
      return _consumableTamilMap[key]!;
    }
    for (var entry in _consumableTamilMap.entries) {
      if (key == entry.key || key.startsWith(entry.key)) {
        return entry.value;
      }
    }
    return name;
  }

  String translateConsumable(String name) {
    if (locale.languageCode != 'ta') return name;
    final key = name.trim().toLowerCase();
    if (_consumableTamilMap.containsKey(key)) {
      return _consumableTamilMap[key]!;
    }
    for (var entry in _consumableTamilMap.entries) {
      if (key == entry.key || key.startsWith(entry.key)) {
        return entry.value;
      }
    }
    if (_procedureTamilMap.containsKey(key)) {
      return _procedureTamilMap[key]!;
    }
    for (var entry in _procedureTamilMap.entries) {
      if (key == entry.key || key.startsWith(entry.key)) {
        return entry.value;
      }
    }
    return name;
  }
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => ['en', 'ta'].contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(AppLocalizations(locale));
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

extension AppLocalizationExtension on BuildContext {
  String tr(String key, {String? fallback, Map<String, String>? params}) {
    return AppLocalizations.of(
      this,
    ).translate(key, fallback: fallback, params: params);
  }

  String translateMedicine(String name) {
    return AppLocalizations.of(this).translateMedicine(name);
  }

  String translateProcedure(String name) {
    return AppLocalizations.of(this).translateProcedure(name);
  }

  bool get isTamil {
    if (!mounted) return false;
    try {
      return Localizations.localeOf(this).languageCode == 'ta';
    } catch (_) {
      return false;
    }
  }

  String pageOfTotal(int current, int total) {
    if (isTamil) {
      return 'பக்கம் $current / $total';
    }
    return 'Page $current of $total';
  }

  String showingEntries({
    required int start,
    required int end,
    required int total,
    String? itemType,
  }) {
    if (isTamil) {
      final type = itemType == 'visits' ? 'வருகைகளில்' : 'பதிவுகளில்';
      return 'மொத்தம் $total $type ${total == 0 ? 0 : start} முதல் $end வரை காட்டப்படுகிறது';
    }
    final type = itemType == 'visits' ? 'visits' : 'entries';
    return 'Showing ${total == 0 ? 0 : start} to $end of $total $type';
  }

  String translateConsumable(String name) {
    return AppLocalizations.of(this).translateConsumable(name);
  }

  String translateRole(String role) {
    switch (role.trim().toLowerCase()) {
      case 'nurse':
        return tr('nurse', fallback: 'Nurse');
      case 'home care nurse':
      case 'home_care_nurse':
        return Localizations.localeOf(this).languageCode == 'ta'
            ? 'வீட்டு பராமரிப்பு செவிலியர்'
            : 'Home Care Nurse';
      case 'head nurse':
      case 'head_nurse':
        return tr('head_nurse', fallback: 'Head Nurse');
      case 'doctor':
        return tr('doctor', fallback: 'Doctor');
      case 'admin':
      case 'administrator':
        return tr('admin', fallback: 'Administrator');
      case 'super admin':
      case 'super_admin':
        return tr('super_admin', fallback: 'Super Administrator');
      case 'front desk':
      case 'receptionist':
        return tr('front_desk', fallback: 'Front Desk');
      case 'lab technician':
      case 'lab_technician':
        return tr('lab_technician', fallback: 'Lab Technician');
      case 'pharmacist':
        return tr('pharmacist', fallback: 'Pharmacist');
      case 'inventory manager':
      case 'inventory_manager':
        return tr('inventory_manager', fallback: 'Inventory Manager');
      case 'anaesthetist':
        return tr('anaesthetist', fallback: 'Anaesthetist');
      default:
        return role;
    }
  }
}
