import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../utils/app_theme.dart';
import '../models/patient_model.dart';
import '../models/user_model.dart';
import '../models/appointment_model.dart';
import '../controllers/patient_controller.dart';
import '../controllers/admin_controller.dart';
import '../controllers/appointment_controller.dart';
import '../widgets/custom_dropdown_search.dart';
import '../widgets/appointment_details_dialog.dart';
import '../widgets/check_in_vitals_dialog.dart';
import '../widgets/billing_receipt_dialog.dart';
import '../utils/date_formatter.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';

class MocDocAppointmentsView extends StatefulWidget {
  final String? initialViewMode;
  final ValueChanged<String>? onViewModeChanged;
  final bool hideHeader;

  const MocDocAppointmentsView({
    Key? key,
    this.initialViewMode,
    this.onViewModeChanged,
    this.hideHeader = false,
  }) : super(key: key);

  @override
  State<MocDocAppointmentsView> createState() => _MocDocAppointmentsViewState();
}

class _MocDocAppointmentsViewState extends State<MocDocAppointmentsView> {
  // Navigation tabs: Doctor View, Hospital View, Combo View
  String _currentViewMode = 'Doctor View';

  // Filters
  DateTime _filterDate = DateTime.now();
  DateTime _currentMonth = DateTime.now();
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();
  String _slotSearchQuery = '';
  final TextEditingController _slotSearchCtrl = TextEditingController();
  String _selectedHospitalDepartment = 'All Departments';
  bool _showFullMonthCalendarOnMobile = false;

  // Selected doctor for "Doctor View"
  UserModel? _selectedFilterDoctor;

  // Controllers
  final PatientController _patientController = PatientController();
  final AdminController _adminController = AdminController();
  final AppointmentController _appointmentController = AppointmentController();

  // Local Data State
  List<PatientModel> _patients = [];
  List<UserModel> _doctors = [];
  List<AppointmentModel> _appointments = [];
  List<String> _departments = [];
  bool _isLoading = false;
  String? _errorMessage;

  // Selected Booking Details (when booking a slot)
  UserModel? _bookingDoctor;
  String? _bookingTime;
  PatientModel? _bookingPatient;
  String? _bookingApptType;
  final List<String> _apptTypes = [
    'Routine',
    'Follow Up',
    'New Visit',
    'Scheduled',
    'Emergency',
    'Home Visit',
  ];

  // Booking Form controllers
  final TextEditingController _bpSystolicController = TextEditingController();
  final TextEditingController _bpDiastolicController = TextEditingController();
  final TextEditingController _sugarController = TextEditingController();
  final TextEditingController _tempController = TextEditingController();
  final TextEditingController _reasonController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialViewMode != null) {
      _currentViewMode = widget.initialViewMode!;
    }
    _fetchData();
  }

  @override
  void didUpdateWidget(covariant MocDocAppointmentsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialViewMode != null &&
        widget.initialViewMode != oldWidget.initialViewMode) {
      setState(() {
        _currentViewMode = widget.initialViewMode!;
      });
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _slotSearchCtrl.dispose();
    _bpSystolicController.dispose();
    _bpDiastolicController.dispose();
    _sugarController.dispose();
    _tempController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _fetchData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final patients = await _patientController.fetchPatients();
      final doctors = await _adminController.fetchStaff(role: 'Doctor');
      final appointments = await _appointmentController.fetchAppointments();
      final specializations = await _adminController.fetchSpecializations();

      final activeDoctors = doctors.where((d) {
        if (d.status.toLowerCase() != 'active') return false;
        final dp = d.doctorProfile;
        if (dp == null) return false;
        if (dp.slotStartTime == null || dp.slotStartTime!.trim().isEmpty)
          return false;
        if (dp.slotEndTime == null || dp.slotEndTime!.trim().isEmpty)
          return false;
        if (dp.slotDuration == null || dp.slotDuration!.trim().isEmpty)
          return false;
        if (dp.availableDays == null || dp.availableDays!.isEmpty) return false;
        return true;
      }).toList();

      activeDoctors.sort((a, b) => a.fullname.compareTo(b.fullname));
      appointments.sort(_compareAppointmentTime);

      if (!mounted) return;
      setState(() {
        _patients = patients;
        _doctors = activeDoctors;
        _appointments = appointments;

        final activeDocSpecializations = _doctors
            .map((d) => d.specialization)
            .where((s) => s != null)
            .toSet();
        _departments = specializations
            .map((e) => e['name'].toString())
            .where((name) => activeDocSpecializations.contains(name))
            .toList();

        // Restore selection if doctor still exists after reload
        if (_selectedFilterDoctor != null) {
          final stillExists = _doctors
              .where((d) => d.id == _selectedFilterDoctor!.id)
              .toList();
          if (stillExists.isNotEmpty) {
            _selectedFilterDoctor = stillExists.first;
          } else {
            _selectedFilterDoctor = null;
          }
        }
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  // --- SLOT GENERATOR LOGIC ---
  List<String> _generateSlotsForDoctor(UserModel doctor) {
    int duration = 30; // default 30 mins
    if (doctor.slotDuration != null && doctor.slotDuration!.trim().isNotEmpty) {
      final digits = RegExp(r'\d+').firstMatch(doctor.slotDuration!)?.group(0);
      if (digits != null) {
        duration = int.tryParse(digits) ?? 30;
      }
    }
    if (duration <= 0) duration = 30;

    List<String> slots = [];

    // 1. Primary: Doctor's Consultation Hours (slotStartTime to slotEndTime)
    if (doctor.slotStartTime != null &&
        doctor.slotStartTime!.trim().isNotEmpty &&
        doctor.slotEndTime != null &&
        doctor.slotEndTime!.trim().isNotEmpty) {
      try {
        DateTime start = _parseTime(doctor.slotStartTime!.trim());
        DateTime end = _parseTime(doctor.slotEndTime!.trim());
        DateTime current = start;
        while (current.isBefore(end)) {
          slots.add(DateFormat('hh:mm a').format(current));
          current = current.add(Duration(minutes: duration));
        }
        if (slots.isNotEmpty) return slots;
      } catch (e) {
        debugPrint('Error generating slots from doctor consultation hours: $e');
      }
    }

    // 2. Secondary: If doctor only configured morning or evening shifts
    final mStartStr = doctor.morningStartTime;
    final mEndStr = doctor.morningEndTime;
    if (mStartStr != null &&
        mStartStr.trim().isNotEmpty &&
        mEndStr != null &&
        mEndStr.trim().isNotEmpty) {
      try {
        DateTime mStart = _parseTime(mStartStr.trim());
        DateTime mEnd = _parseTime(mEndStr.trim());
        DateTime currentM = mStart;
        while (currentM.isBefore(mEnd)) {
          slots.add(DateFormat('hh:mm a').format(currentM));
          currentM = currentM.add(Duration(minutes: duration));
        }
      } catch (e) {
        debugPrint('Error generating morning slots: $e');
      }
    }

    final eStartStr = doctor.eveningStartTime;
    final eEndStr = doctor.eveningEndTime;
    if (eStartStr != null &&
        eStartStr.trim().isNotEmpty &&
        eEndStr != null &&
        eEndStr.trim().isNotEmpty) {
      try {
        DateTime eStart = _parseTime(eStartStr.trim());
        DateTime eEnd = _parseTime(eEndStr.trim());
        DateTime currentE = eStart;
        while (currentE.isBefore(eEnd)) {
          slots.add(DateFormat('hh:mm a').format(currentE));
          currentE = currentE.add(Duration(minutes: duration));
        }
      } catch (e) {
        debugPrint('Error generating evening slots: $e');
      }
    }

    return slots;
  }

  bool _isMorningSlot(String slotTime, [UserModel? doctor]) {
    try {
      final dt = _parseTime(slotTime);
      if (doctor != null &&
          doctor.morningEndTime != null &&
          doctor.morningEndTime!.trim().isNotEmpty) {
        final mEnd = _parseTime(doctor.morningEndTime!.trim());
        return dt.isBefore(mEnd);
      }
      return dt.hour < 13;
    } catch (_) {
      return slotTime.toUpperCase().contains('AM');
    }
  }

  DateTime _parseTime(String timeStr) {
    final timeParts = timeStr.split(' ');
    final hms = timeParts[0].split(':');
    int hour = int.parse(hms[0]);
    int minute = hms.length > 1 ? int.parse(hms[1]) : 0;
    if (timeParts.length > 1) {
      if (timeParts[1].toUpperCase() == 'PM' && hour < 12) hour += 12;
      if (timeParts[1].toUpperCase() == 'AM' && hour == 12) hour = 0;
    }
    return DateTime(2026, 1, 1, hour, minute);
  }

  bool _isDoctorAvailableOnDate(UserModel doctor, DateTime date) {
    final weekDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final dayName = weekDays[date.weekday - 1];
    final dateStr = DateFormat('dd/MM/yyyy').format(date);

    if (doctor.availableDays == null ||
        !doctor.availableDays!.contains(dayName)) {
      return false;
    }
    if (doctor.weeklyOffDays != null &&
        doctor.weeklyOffDays!.contains(dayName)) {
      return false;
    }
    if (doctor.specificLeaveDates != null &&
        doctor.specificLeaveDates!.contains(dateStr)) {
      return false;
    }
    return true;
  }

  // Find appointment in a specific slot
  AppointmentModel? _getAppointmentInSlot(
    UserModel doctor,
    String slotTime,
    DateTime date,
  ) {
    final dateStr = DateFormat('dd/MM/yyyy').format(date);
    final match = _appointments.where((a) {
      final s = a.status.trim().toLowerCase();
      return a.doctorName == doctor.fullname &&
          a.appointmentDate == dateStr &&
          a.appointmentTime == slotTime &&
          a.status != 'Cancelled' &&
          s != 'admitted' &&
          s != 'admission requested';
    }).toList();
    return match.isNotEmpty ? match.first : null;
  }

  // --- ACTIONS ---
  void _openBookingDialog(UserModel doctor, String slotTime) {
    if (_isSlotInPast(slotTime, _filterDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Cannot book an appointment for an expired or past-time slot.',
          ),
          backgroundColor: AppTheme.dangerColor,
        ),
      );
      return;
    }

    setState(() {
      _bookingDoctor = doctor;
      _bookingTime = slotTime;
      _bookingPatient = null;
      _bookingApptType = null;
      _bpSystolicController.clear();
      _bpDiastolicController.clear();
      _sugarController.clear();
      _tempController.clear();
      _reasonController.clear();
    });

    Map<String, dynamic>? feePreview;
    bool isLoadingFee = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          void fetchFee(PatientModel? patient, String? apptType) async {
            if (patient == null ||
                patient.id == null ||
                apptType == null ||
                apptType.trim().isEmpty) {
              setDialogState(() {
                feePreview = null;
                isLoadingFee = false;
              });
              return;
            }
            setDialogState(() {
              isLoadingFee = true;
            });
            try {
              final preview = await _appointmentController
                  .previewConsultationFee(
                    patientId: patient.id!,
                    doctorId: doctor.id,
                    doctorName: doctor.fullname,
                    appointmentDate: DateFormat(
                      'yyyy-MM-dd',
                    ).format(_filterDate),
                    appointmentType: apptType,
                  );
              setDialogState(() {
                feePreview = preview;
                isLoadingFee = false;
              });
            } catch (e) {
              setDialogState(() {
                isLoadingFee = false;
              });
            }
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Book Appointment Slot',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Dr. ${doctor.fullname} | $slotTime',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            content: Container(
              width: 500,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildLabel('Select Patient *'),
                    _buildDropdown<PatientModel>(
                      hint: 'Search patient...',
                      value: _bookingPatient,
                      items: _patients,
                      itemLabel: (p) => '${p.name} (${p.patientId ?? "N/A"})',
                      onChanged: (val) {
                        setDialogState(() {
                          _bookingPatient = val;
                        });
                        fetchFee(val, _bookingApptType);
                      },
                    ),
                    const SizedBox(height: 16),
                    _buildLabel('Appointment Type *'),
                    _buildDropdown<String>(
                      hint: 'Select Appointment Type',
                      value: _bookingApptType,
                      items: _apptTypes,
                      itemLabel: (s) => s,
                      validator: (val) {
                        if (val == null ||
                            val.trim().isEmpty ||
                            _bookingApptType == null ||
                            _bookingApptType!.trim().isEmpty) {
                          return 'Appointment Type is required';
                        }
                        return null;
                      },
                      onChanged: (val) {
                        setDialogState(() {
                          _bookingApptType = val;
                        });
                        if (val != null) {
                          fetchFee(_bookingPatient, val);
                        }
                      },
                    ),
                    if (isLoadingFee) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: const Row(
                          children: [
                            SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Checking OPD consultation validity & fee...',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondaryColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else if (feePreview != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: (feePreview!['is_followup'] == true)
                              ? const Color(0xFFF0FDF4)
                              : const Color(0xFFF0F9FF),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: (feePreview!['is_followup'] == true)
                                ? const Color(0xFF86EFAC)
                                : const Color(0xFFBAE6FD),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: (feePreview!['is_followup'] == true)
                                    ? const Color(0xFFDCFCE7)
                                    : const Color(0xFFE0F2FE),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                (feePreview!['is_followup'] == true)
                                    ? Icons.verified_outlined
                                    : Icons.receipt_long_outlined,
                                size: 18,
                                color: (feePreview!['is_followup'] == true)
                                    ? const Color(0xFF16A34A)
                                    : AppTheme.primaryColor,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        (feePreview!['is_followup'] == true)
                                            ? 'FREE FOLLOW-UP VISIT'
                                            : 'OPD CONSULTATION FEE',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 0.5,
                                          color:
                                              (feePreview!['is_followup'] ==
                                                  true)
                                              ? const Color(0xFF15803D)
                                              : AppTheme.primaryColor,
                                        ),
                                      ),
                                      Text(
                                        '₹${((feePreview!['applicable_fee'] ?? 0) as num).toStringAsFixed(0)}',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color:
                                              (feePreview!['is_followup'] ==
                                                  true)
                                              ? const Color(0xFF16A34A)
                                              : AppTheme.primaryColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    feePreview!['reason'] ?? '',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.textSecondaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    _buildLabel('Reason for Visit *'),
                    _buildTextField(
                      controller: _reasonController,
                      hint: 'Fever, checkup, etc.',
                      isNumeric: false,
                      maxLength: 500,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[a-zA-Z0-9\s.,/#\-\(\):;]'),
                        ),
                        LengthLimitingTextInputFormatter(500),
                      ],
                      validator: (val) {
                        final text = val?.trim() ?? '';
                        if (text.isEmpty) {
                          return 'Reason for visit is required';
                        }
                        if (!RegExp(r'[a-zA-Z]').hasMatch(text)) {
                          return 'Reason must contain at least one alphabet character';
                        }
                        if (text.length > 500) {
                          return 'Reason must not exceed 500 characters';
                        }
                        return null;
                      },
                      onChanged: (_) => setDialogState(() {}),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Vitals (Optional)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildLabel('BP (Systolic)'),
                              _buildTextField(
                                controller: _bpSystolicController,
                                hint: 'e.g. 120',
                                maxLength: 3,
                                validator: (val) {
                                  final text = val?.trim() ?? '';
                                  if (text.isEmpty) return null;
                                  final num = int.tryParse(text);
                                  if (num == null || num < 90 || num > 300)
                                    return '90 - 300';
                                  return null;
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildLabel('BP (Diastolic)'),
                              _buildTextField(
                                controller: _bpDiastolicController,
                                hint: 'e.g. 80',
                                maxLength: 3,
                                validator: (val) {
                                  final text = val?.trim() ?? '';
                                  if (text.isEmpty) return null;
                                  final num = int.tryParse(text);
                                  if (num == null || num < 50 || num > 180)
                                    return '50 - 180';
                                  return null;
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildLabel('Sugar Level (mg/dL)'),
                              _buildTextField(
                                controller: _sugarController,
                                hint: 'e.g. 100',
                                maxLength: 6,
                                validator: (val) {
                                  final text = val?.trim() ?? '';
                                  if (text.isEmpty) return null;
                                  final num = double.tryParse(text);
                                  if (num == null || num < 30 || num > 600)
                                    return '30 - 600';
                                  return null;
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildLabel('Temperature (°F)'),
                              _buildTextField(
                                controller: _tempController,
                                hint: 'e.g. 98.6',
                                maxLength: 5,
                                validator: (val) {
                                  final text = val?.trim() ?? '';
                                  if (text.isEmpty) return null;
                                  final num = double.tryParse(text);
                                  if (num == null || num < 90 || num > 115)
                                    return '90 - 115';
                                  return null;
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            actions: [
              OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: AppTheme.cancelButton,
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed:
                    (_bookingPatient == null ||
                        _bookingApptType == null ||
                        _bookingApptType!.isEmpty ||
                        _reasonController.text.trim().isEmpty)
                    ? null
                    : () async {
                        try {
                          _validateForm();
                          final hasVitals =
                              _bpSystolicController.text.trim().isNotEmpty &&
                              _tempController.text.trim().isNotEmpty;

                          final newAppt = AppointmentModel(
                            doctorId: doctor.id,
                            patientId: _bookingPatient!.id!,
                            patientName: _bookingPatient!.name,
                            department: doctor.specialization ?? 'General',
                            doctorName: doctor.fullname,
                            appointmentDate: DateFormat(
                              'dd/MM/yyyy',
                            ).format(_filterDate),
                            appointmentTime: _bookingTime!,
                            appointmentType: _bookingApptType!,
                            consultationFee:
                                (feePreview != null &&
                                    feePreview!['applicable_fee'] != null)
                                ? ((feePreview!['applicable_fee'] as num)
                                      .toDouble())
                                : null,
                            isFollowup: feePreview?['is_followup'] == true,
                            bloodPressureSystolic: int.tryParse(
                              _bpSystolicController.text,
                            ),
                            bloodPressureDiastolic: int.tryParse(
                              _bpDiastolicController.text,
                            ),
                            sugarLevel: double.tryParse(_sugarController.text),
                            temperature: double.tryParse(_tempController.text),
                            reasonForVisit: _reasonController.text,
                            status: hasVitals ? 'Waiting' : 'Confirmed',
                          );

                          await _appointmentController.bookAppointment(newAppt);
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Appointment booked successfully!'),
                              backgroundColor: Colors.green,
                            ),
                          );
                          _fetchData();
                        } catch (e) {
                          final cleanMsg = e
                              .toString()
                              .replaceAll('Exception: ', '')
                              .replaceAll('Error: ', '')
                              .trim();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                cleanMsg.isNotEmpty
                                    ? cleanMsg
                                    : 'Unable to book appointment. Please try again.',
                              ),
                              backgroundColor: AppTheme.dangerColor,
                            ),
                          );
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.dangerColor,
                  disabledBackgroundColor: AppTheme.dangerColor.withOpacity(
                    0.4,
                  ),
                  foregroundColor: Colors.white,
                  disabledForegroundColor: Colors.white.withOpacity(0.7),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 16,
                  ),
                  minimumSize: const Size(130, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: const Text('Confirm Booking'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _validateForm() {
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      throw 'Reason for visit is required';
    }
    if (!RegExp(r'[a-zA-Z]').hasMatch(reason)) {
      throw 'Reason for visit must contain at least one alphabet character';
    }
    if (reason.length > 500) {
      throw 'Reason for visit must not exceed 500 characters';
    }

    final sys = _bpSystolicController.text.trim();
    final dia = _bpDiastolicController.text.trim();
    final sugar = _sugarController.text.trim();
    final temp = _tempController.text.trim();

    if (sys.isNotEmpty) {
      final val = int.tryParse(sys);
      if (val == null || val < 90 || val > 300)
        throw 'BP Systolic must be 90 - 300 mmHg';
    }
    if (dia.isNotEmpty) {
      final val = int.tryParse(dia);
      if (val == null || val < 50 || val > 180)
        throw 'BP Diastolic must be 50 - 180 mmHg';
    }
    if (sugar.isNotEmpty) {
      final val = double.tryParse(sugar);
      if (val == null || val < 30 || val > 600)
        throw 'Sugar Level must be 30 - 600 mg/dL';
    }
    if (temp.isNotEmpty) {
      final val = double.tryParse(temp);
      if (val == null || val < 90 || val > 115)
        throw 'Temperature must be 90 - 115 °F';
    }
  }

  Color getDarkStatusBg(String status) {
    switch (status.toLowerCase()) {
      case 'confirmed':
      case 'booked':
        return const Color(0xFF1E40AF); // Dark Blue
      case 'arrived':
      case 'checked-in':
      case 'waiting':
        return const Color(0xFF0F766E); // Dark Teal
      case 'in consultation':
        return const Color(0xFFB45309); // Dark Amber
      case 'completed':
        return const Color(0xFF15803D); // Dark Green
      case 'cancelled':
        return const Color(0xFFB91C1C); // Dark Red
      default:
        return const Color(0xFF475569); // Dark Slate
    }
  }

  int _compareAppointmentTime(AppointmentModel a, AppointmentModel b) {
    if (a.appointmentTime.isEmpty && b.appointmentTime.isEmpty) return 0;
    if (a.appointmentTime.isEmpty) return 1;
    if (b.appointmentTime.isEmpty) return -1;

    DateTime? parseTime(String t) {
      final clean = t.trim();
      final formats = [
        DateFormat('hh:mm a'),
        DateFormat('h:mm a'),
        DateFormat('hh:mma'),
        DateFormat('h:mma'),
        DateFormat('HH:mm:ss'),
        DateFormat('HH:mm'),
      ];
      for (final f in formats) {
        try {
          return f.parse(clean);
        } catch (_) {}
      }
      return null;
    }

    final dtA = parseTime(a.appointmentTime);
    final dtB = parseTime(b.appointmentTime);

    if (dtA != null && dtB != null) {
      return dtA.compareTo(dtB);
    }
    return a.appointmentTime.compareTo(b.appointmentTime);
  }

  void _showMoreAppointmentsDialog(
    DateTime date,
    List<AppointmentModel> appts,
  ) {
    final sortedAppts = List<AppointmentModel>.from(appts)
      ..sort(_compareAppointmentTime);

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
          contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.event_note,
                    color: AppTheme.primaryColor,
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Appointments - ${DateFormat('dd MMM yyyy').format(date)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: AppTheme.textPrimaryColor,
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Color(0xFF64748B)),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          content: Container(
            width: 480,
            constraints: const BoxConstraints(maxHeight: 450),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: sortedAppts.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final a = sortedAppts[index];
                final statusColor = AppTheme.getStatusTextColor(a.status);
                final statusBg = AppTheme.getStatusBgColor(a.status);

                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.borderColor.withOpacity(0.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: AppTheme.primaryColor.withOpacity(0.1),
                        child: Text(
                          a.patientName.isNotEmpty
                              ? a.patientName[0].toUpperCase()
                              : 'P',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryColor,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a.patientName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: AppTheme.textPrimaryColor,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(
                                  Icons.access_time,
                                  size: 12,
                                  color: AppTheme.textSecondaryColor,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  a.appointmentTime,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.textSecondaryColor,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: statusBg,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    a.status,
                                    style: TextStyle(
                                      color: statusColor,
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.visibility_outlined, size: 14),
                        label: const Text(
                          'Details',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.primaryColor,
                          side: const BorderSide(color: AppTheme.primaryColor),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () {
                          _openViewDetailsDialog(a);
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  void _openViewDetailsDialog(AppointmentModel appt) {
    showDialog(
      context: context,
      builder: (context) => AppointmentDetailsDialog(
        appointment: appt,
        editVitalsOnly: false,
        onRefresh: _fetchData,
      ),
    );
  }

  void _openVitalsEntryDialog(AppointmentModel appt) {
    final apptDt = DateFormatter.toDateTime(appt.appointmentDate);
    if (apptDt != null) {
      final now = DateTime.now();
      final todayMidnight = DateTime(now.year, now.month, now.day);
      final apptMidnight = DateTime(apptDt.year, apptDt.month, apptDt.day);
      if (apptMidnight.isAfter(todayMidnight)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Vitals collection is disabled for future-dated appointments.',
            ),
            backgroundColor: Color(0xFFB45309),
          ),
        );
        _openViewDetailsDialog(appt);
        return;
      }
    }
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AppointmentDetailsDialog(
        appointment: appt,
        editVitalsOnly: true,
        onRefresh: _fetchData,
      ),
    );
  }

  void _cancelAppointment(AppointmentModel appt) async {
    final formKey = GlobalKey<FormState>();
    final ctrl = TextEditingController();
    String? cancelReason;

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: AppTheme.dangerColor,
                size: 24,
              ),
              SizedBox(width: 8),
              Text(
                'Cancel Appointment',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimaryColor,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Are you sure you want to cancel the appointment for ${appt.patientName}?',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildLabel('Cancellation Reason *'),
                  TextFormField(
                    controller: ctrl,
                    maxLines: 3,
                    maxLength: 200,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                        RegExp(r'[a-zA-Z0-9\s.,/#\-\(\):;]'),
                      ),
                      LengthLimitingTextInputFormatter(200),
                    ],
                    decoration: InputDecoration(
                      hintText: 'Enter reason for cancellation...',
                      hintStyle: const TextStyle(
                        color: AppTheme.textMutedColor,
                        fontSize: 13,
                      ),
                      filled: true,
                      fillColor: const Color(0xFFF1F5F9),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: AppTheme.borderColor,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: AppTheme.borderColor,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: AppTheme.primaryColor,
                          width: 1.5,
                        ),
                      ),
                      errorBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: AppTheme.dangerColor,
                          width: 1.5,
                        ),
                      ),
                      focusedErrorBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: AppTheme.dangerColor,
                          width: 1.5,
                        ),
                      ),
                    ),
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.textPrimaryColor,
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Cancellation reason is required';
                      }
                      if (val.trim().length < 3) {
                        return 'Reason must be at least 3 characters';
                      }
                      if (val.trim().length > 200) {
                        return 'Reason cannot exceed 200 characters';
                      }
                      if (!RegExp(r'[a-zA-Z]').hasMatch(val)) {
                        return 'Reason must contain at least one letter';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.textSecondaryColor,
                side: const BorderSide(color: AppTheme.borderColor),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('Back'),
            ),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  cancelReason = ctrl.text.trim();
                  Navigator.pop(context);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.dangerColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                elevation: 0,
              ),
              child: const Text('Cancel Appointment'),
            ),
          ],
        );
      },
    );

    if (cancelReason != null) {
      try {
        await _appointmentController.updateStatus(
          appt.id!,
          'Cancelled',
          cancellationReason: cancelReason,
        );
        _fetchData();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Appointment cancelled successfully'),
              backgroundColor: AppTheme.secondaryColor,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: $e'),
              backgroundColor: AppTheme.dangerColor,
            ),
          );
        }
      }
    }
  }

  void _checkInAppointment(AppointmentModel appt) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final apptDt = DateFormatter.toDateTime(appt.appointmentDate);

    if (apptDt != null) {
      final apptDay = DateTime(apptDt.year, apptDt.month, apptDt.day);
      if (apptDay.isAfter(today)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Cannot check in before the appointment date.'),
              backgroundColor: AppTheme.dangerColor,
            ),
          );
        }
        return;
      }
    }

    await showDialog(
      context: context,
      builder: (ctx) =>
          CheckInVitalsDialog(appointment: appt, onCompleted: _fetchData),
    );
  }

  Future<void> _startConsultation(AppointmentModel appt) async {
    final userRole =
        Provider.of<AuthProvider>(context, listen: false).user?.role ?? '';
    if (userRole.toLowerCase() == 'nurse') return;
    try {
      await _appointmentController.updateStatus(appt.id!, 'In Consultation');
      _fetchData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Consultation started for ${appt.patientName}.'),
            backgroundColor: AppTheme.secondaryColor,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to start consultation: $e'),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
      }
    }
  }

  // --- REUSABLE UI BUILDERS ---
  Widget _buildLabel(String label) {
    final bool hasStar = label.endsWith(' *');
    final String baseText = hasStar
        ? label.substring(0, label.length - 2)
        : label;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: RichText(
        text: TextSpan(
          text: baseText,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.black,
            fontFamily: AppTheme.fontFamily,
          ),
          children: [
            if (hasStar)
              const TextSpan(
                text: ' *',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    bool isNumeric = true,
    int? maxLength,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
    ValueChanged<String>? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      onChanged: onChanged,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: validator,
      decoration: InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: const Color(0xFFF1F5F9),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        isDense: true,
        counterText: '',
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(
            color: AppTheme.primaryColor,
            width: 1.4,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppTheme.dangerColor, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppTheme.dangerColor, width: 1.5),
        ),
      ),
      style: const TextStyle(fontSize: 14, color: Color(0xFF1E293B)),
      maxLength: maxLength,
      keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
      inputFormatters:
          inputFormatters ??
          (isNumeric
              ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))]
              : [
                  FilteringTextInputFormatter.allow(
                    RegExp(r'[a-zA-Z0-9\s.,/#\-\(\):;]'),
                  ),
                  LengthLimitingTextInputFormatter(maxLength ?? 500),
                ]),
    );
  }

  Widget _buildDropdown<T>({
    required String hint,
    T? value,
    required List<T> items,
    required String Function(T) itemLabel,
    required Function(T?) onChanged,
    Color? fillColor,
    Color? borderColor,
    FormFieldValidator<String>? validator,
  }) {
    final map = <String, String>{};
    for (int i = 0; i < items.length; i++) {
      map[i.toString()] = itemLabel(items[i]);
    }

    String? selectedIndexString;
    if (value != null) {
      final idx = items.indexOf(value);
      if (idx != -1) {
        selectedIndexString = idx.toString();
      }
    }

    return CustomDropdownSearch(
      label: '',
      hint: hint,
      value: selectedIndexString,
      dropdownMap: map,
      fillColor: fillColor,
      borderColor: borderColor,
      validator: validator,
      onChanged: (val) {
        if (val != null) {
          final idx = int.tryParse(val);
          if (idx != null && idx >= 0 && idx < items.length) {
            onChanged(items[idx]);
          } else {
            onChanged(null);
          }
        } else {
          onChanged(null);
        }
      },
    );
  }

  // --- VIEW RENDERING DECIDER ---
  @override
  Widget build(BuildContext context) {
    final bool isMobile = MediaQuery.of(context).size.width < 900;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.hideHeader) _buildTopHeader(isMobile),
        _buildFiltersRow(isMobile),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _errorMessage != null
              ? _buildErrorView()
              : _buildSelectedView(isMobile),
        ),
      ],
    );

    if (widget.hideHeader) {
      return content;
    }

    return Scaffold(backgroundColor: AppTheme.backgroundColor, body: content);
  }

  Widget _buildErrorView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline,
            size: 48,
            color: AppTheme.dangerColor,
          ),
          const SizedBox(height: 12),
          Text(
            _errorMessage!,
            style: const TextStyle(
              color: AppTheme.dangerColor,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton(onPressed: _fetchData, child: const Text('Retry')),
        ],
      ),
    );
  }

  Widget _buildTopHeader(bool isMobile) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        isMobile ? 16 : 24,
        24,
        isMobile ? 16 : 24,
        8,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Appointments',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Hospital metrics, and departmental view',
                  style: TextStyle(
                    color: AppTheme.textSecondaryColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: _fetchData,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
    );
  }

  Widget _buildSearchInput({required String searchHint, double height = 40}) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          const Icon(
            Icons.search_rounded,
            size: 18,
            color: AppTheme.textSecondaryColor,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _searchQuery = v),
              decoration: InputDecoration(
                hintText: searchHint,
                hintStyle: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.textSecondaryColor,
                  fontWeight: FontWeight.normal,
                ),
                filled: false,
                fillColor: Colors.transparent,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                isDense: true,
              ),
              style: const TextStyle(
                fontSize: 13,
                color: AppTheme.textPrimaryColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (_searchQuery.isNotEmpty)
            GestureDetector(
              onTap: () {
                _searchCtrl.clear();
                setState(() => _searchQuery = '');
              },
              child: const Icon(
                Icons.cancel,
                size: 16,
                color: AppTheme.textSecondaryColor,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFiltersRow(bool isMobile) {
    if (widget.hideHeader) {
      if (_currentViewMode == 'Combo View') {
        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 16 : 24,
            vertical: 8,
          ),
          child: _buildSearchInput(
            searchHint: 'Search by patient name, ID, phone, doctor...',
          ),
        );
      }
      return const SizedBox.shrink();
    }

    final modes = [
      {'key': 'Table', 'label': 'Table View'},
      {'key': 'Hospital View', 'label': 'Hospital View'},
      {'key': 'Doctor View', 'label': 'Doctor View'},
      {'key': 'Combo View', 'label': 'Hospital & Doctor View'},
    ];

    final switcherWidget = Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: modes.map((m) {
          final isSel = _currentViewMode == m['key'];
          return InkWell(
            onTap: () {
              if (widget.onViewModeChanged != null) {
                widget.onViewModeChanged!(m['key']!);
              }
              setState(() => _currentViewMode = m['key']!);
            },
            borderRadius: BorderRadius.circular(8),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: isSel ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                boxShadow: isSel
                    ? [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : [],
              ),
              child: Text(
                m['label']!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: isSel
                      ? AppTheme.primaryColor
                      : AppTheme.textSecondaryColor,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );

    String searchHint = 'Search doctors by name, ID, or department...';
    if (_currentViewMode == 'Combo View') {
      searchHint = 'Search by patient name, ID, phone, doctor...';
    }

    if (isMobile) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: switcherWidget,
            ),
            if (_currentViewMode != 'Doctor View') ...[
              const SizedBox(height: 10),
              _buildSearchInput(searchHint: searchHint),
            ],
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
      child: Row(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: switcherWidget,
          ),
          if (_currentViewMode != 'Doctor View') ...[
            const Spacer(),
            SizedBox(
              width: 320,
              child: _buildSearchInput(searchHint: searchHint),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSelectedView(bool isMobile) {
    switch (_currentViewMode) {
      case 'Doctor View':
        return _buildDoctorView(isMobile);
      case 'Hospital View':
        return _buildHospitalView(isMobile);
      case 'Combo View':
        return _buildComboView(isMobile);
      default:
        return _buildDoctorView(isMobile);
    }
  }

  // --- 1. DOCTOR VIEW MODE ---
  Widget _buildDoctorView(bool isMobile) {
    if (_doctors.isEmpty) {
      return const Center(
        child: Text(
          'No doctors available.',
          style: TextStyle(color: AppTheme.textSecondaryColor),
        ),
      );
    }

    // No doctor selected yet — show prompt
    if (_selectedFilterDoctor == null) {
      if (isMobile) {
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildDoctorSelectorBar(isMobile),
              const SizedBox(height: 24),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withOpacity(0.05),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.search,
                        size: 48,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Select a Doctor to View Schedule',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Use the search bar above to find and select a doctor.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildDoctorSelectorBar(isMobile),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withOpacity(0.05),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.search,
                        size: 56,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Select a Doctor to View Schedule',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Use the search bar above to find and select a doctor.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondaryColor,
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

    final slots = _generateSlotsForDoctor(_selectedFilterDoctor!);
    final bool isDocAvailable = _isDoctorAvailableOnDate(
      _selectedFilterDoctor!,
      _filterDate,
    );

    if (isMobile) {
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildDoctorSelectorBar(isMobile),
            const SizedBox(height: 10),
            _buildMobileDateSelector(_selectedFilterDoctor!),
            const SizedBox(height: 16),
            const Divider(height: 1, color: AppTheme.borderColor),
            const SizedBox(height: 12),
            _buildSlotsPanel(isMobile, slots, isDocAvailable),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildDoctorSelectorBar(isMobile),
        const SizedBox(height: 8),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 3,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 0, 16, 24),
                  child: _buildMonthlyCalendar(_selectedFilterDoctor!),
                ),
              ),
              Container(
                width: 440,
                padding: const EdgeInsets.fromLTRB(16, 0, 24, 24),
                decoration: const BoxDecoration(
                  border: Border(left: BorderSide(color: AppTheme.borderColor)),
                ),
                child: _buildSlotsPanel(isMobile, slots, isDocAvailable),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDoctorSelectorBar(bool isMobile) {
    final dropdownWidget = _buildDropdown<UserModel>(
      hint: 'Search/Select Doctor',
      value: _selectedFilterDoctor,
      items: _doctors,
      itemLabel: (doc) =>
          '${doc.fullname} (${doc.staffUniqueId ?? "N/A"}) - ${doc.specialization ?? "General"}',
      fillColor: Colors.white,
      borderColor: AppTheme.borderColor,
      onChanged: (val) {
        if (val != null) {
          setState(() => _selectedFilterDoctor = val);
        }
      },
    );

    if (isMobile) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 4),
        child: SizedBox(width: double.infinity, child: dropdownWidget),
      );
    }

    Widget? doctorCard;
    if (_selectedFilterDoctor != null) {
      doctorCard = Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.primaryColor.withOpacity(0.04),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.primaryColor.withOpacity(0.15)),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: AppTheme.primaryColor,
              child: const Icon(Icons.person, color: Colors.white, size: 16),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Dr. ${_selectedFilterDoctor!.fullname}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: AppTheme.textPrimaryColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        'ID: ${_selectedFilterDoctor!.staffUniqueId ?? "N/A"}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.textSecondaryColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Text(
                        '|',
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFFCBD5E1),
                        ),
                      ),
                      Text(
                        'Specialization: ${_selectedFilterDoctor!.specialization ?? "General"}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.primaryColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(width: 380, child: dropdownWidget),
          const SizedBox(width: 24),
          if (doctorCard != null) Expanded(child: doctorCard),
        ],
      ),
    );
  }

  Widget _buildMobileDateSelector(UserModel doctor) {
    final now = DateTime.now();
    final isSelectedToday =
        _filterDate.year == now.year &&
        _filterDate.month == now.month &&
        _filterDate.day == now.day;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar with Month, Today Jump, Date Picker & View Toggle
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left, size: 20),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () {
                  setState(() {
                    _currentMonth = DateTime(
                      _currentMonth.year,
                      _currentMonth.month - 1,
                    );
                    _filterDate = DateTime(
                      _filterDate.year,
                      _filterDate.month - 1,
                      _filterDate.day > 28 ? 28 : _filterDate.day,
                    );
                  });
                },
              ),
              Flexible(
                child: InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _filterDate,
                      firstDate: DateTime(now.year - 1),
                      lastDate: DateTime(now.year + 2),
                    );
                    if (picked != null) {
                      setState(() {
                        _filterDate = picked;
                        _currentMonth = DateTime(picked.year, picked.month, 1);
                      });
                    }
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            DateFormat('MMMM yyyy').format(_currentMonth),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: AppTheme.primaryColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.arrow_drop_down,
                          size: 18,
                          color: AppTheme.primaryColor,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right, size: 20),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () {
                  setState(() {
                    _currentMonth = DateTime(
                      _currentMonth.year,
                      _currentMonth.month + 1,
                    );
                    _filterDate = DateTime(
                      _filterDate.year,
                      _filterDate.month + 1,
                      _filterDate.day > 28 ? 28 : _filterDate.day,
                    );
                  });
                },
              ),
              const Spacer(),
              if (!isSelectedToday)
                InkWell(
                  onTap: () {
                    setState(() {
                      _filterDate = DateTime.now();
                      _currentMonth = DateTime(now.year, now.month, 1);
                    });
                  },
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.secondaryColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: AppTheme.secondaryColor.withOpacity(0.4),
                      ),
                    ),
                    child: const Text(
                      'Today',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.secondaryColor,
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 6),
              IconButton(
                icon: Icon(
                  _showFullMonthCalendarOnMobile
                      ? Icons.view_week_rounded
                      : Icons.calendar_month_rounded,
                  size: 20,
                  color: AppTheme.primaryColor,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                tooltip: _showFullMonthCalendarOnMobile
                    ? 'Show Date Strip'
                    : 'Show Full Month Grid',
                onPressed: () {
                  setState(() {
                    _showFullMonthCalendarOnMobile =
                        !_showFullMonthCalendarOnMobile;
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Date Selector Body
          if (_showFullMonthCalendarOnMobile)
            _buildMobileCompactMonthGrid(doctor)
          else
            _buildMobileHorizontalDateStrip(doctor),
        ],
      ),
    );
  }

  Widget _buildMobileHorizontalDateStrip(UserModel doctor) {
    // Generate dates: 7 days before _filterDate to 21 days after (29 days total)
    final startDate = _filterDate.subtract(const Duration(days: 7));
    final dates = List.generate(29, (i) => startDate.add(Duration(days: i)));

    return SizedBox(
      height: 76,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: dates.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final cellDate = dates[index];
          final isToday =
              cellDate.year == DateTime.now().year &&
              cellDate.month == DateTime.now().month &&
              cellDate.day == DateTime.now().day;
          final isSelected =
              cellDate.year == _filterDate.year &&
              cellDate.month == _filterDate.month &&
              cellDate.day == _filterDate.day;

          final dateStr = DateFormat('dd/MM/yyyy').format(cellDate);
          final dayAppts = _appointments.where((a) {
            final s = a.status.trim().toLowerCase();
            return a.doctorName == doctor.fullname &&
                a.appointmentDate == dateStr &&
                a.status != 'Cancelled' &&
                s != 'admitted' &&
                s != 'admission requested';
          }).toList();

          return InkWell(
            onTap: () {
              setState(() {
                _filterDate = cellDate;
                _currentMonth = DateTime(cellDate.year, cellDate.month, 1);
              });
            },
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 56,
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppTheme.primaryColor
                    : (isToday
                          ? AppTheme.secondaryColor.withOpacity(0.08)
                          : const Color(0xFFF8FAFC)),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? AppTheme.primaryColor
                      : (isToday
                            ? AppTheme.secondaryColor
                            : AppTheme.borderColor),
                  width: isSelected || isToday ? 1.5 : 1.0,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppTheme.primaryColor.withOpacity(0.25),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : [],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    DateFormat('EEE').format(cellDate).toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? Colors.white.withOpacity(0.85)
                          : AppTheme.textSecondaryColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${cellDate.day}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isSelected
                          ? Colors.white
                          : (isToday
                                ? AppTheme.secondaryColor
                                : AppTheme.textPrimaryColor),
                    ),
                  ),
                  const SizedBox(height: 3),
                  if (dayAppts.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Colors.white.withOpacity(0.25)
                            : AppTheme.primaryColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${dayAppts.length}',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: isSelected
                              ? Colors.white
                              : AppTheme.primaryColor,
                        ),
                      ),
                    )
                  else if (isToday)
                    Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Colors.white
                            : AppTheme.secondaryColor,
                        shape: BoxShape.circle,
                      ),
                    )
                  else
                    const SizedBox(height: 4),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMobileCompactMonthGrid(UserModel doctor) {
    final firstDay = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final lastDay = DateTime(_currentMonth.year, _currentMonth.month + 1, 0);
    final daysInMonth = lastDay.day;
    final paddingCells = firstDay.weekday % 7;
    final totalCells = paddingCells + daysInMonth;
    final rowCount = (totalCells / 7).ceil();
    final weekdayNames = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

    return Column(
      children: [
        Row(
          children: weekdayNames
              .map(
                (w) => Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 6.0),
                      child: Text(
                        w,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                          color: AppTheme.textSecondaryColor,
                        ),
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            childAspectRatio: 1.1,
            crossAxisSpacing: 4,
            mainAxisSpacing: 4,
          ),
          itemCount: rowCount * 7,
          itemBuilder: (context, index) {
            if (index < paddingCells || index >= paddingCells + daysInMonth) {
              return const SizedBox.shrink();
            }

            final dayNum = index - paddingCells + 1;
            final cellDate = DateTime(
              _currentMonth.year,
              _currentMonth.month,
              dayNum,
            );
            final isToday =
                cellDate.year == DateTime.now().year &&
                cellDate.month == DateTime.now().month &&
                cellDate.day == DateTime.now().day;
            final isSelected =
                cellDate.year == _filterDate.year &&
                cellDate.month == _filterDate.month &&
                cellDate.day == _filterDate.day;

            final dateStr = DateFormat('dd/MM/yyyy').format(cellDate);
            final dayAppts = _appointments.where((a) {
              final s = a.status.trim().toLowerCase();
              return a.doctorName == doctor.fullname &&
                  a.appointmentDate == dateStr &&
                  a.status != 'Cancelled' &&
                  s != 'admitted' &&
                  s != 'admission requested';
            }).toList();

            return InkWell(
              onTap: () {
                setState(() {
                  _filterDate = cellDate;
                });
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppTheme.primaryColor
                      : (isToday
                            ? AppTheme.secondaryColor.withOpacity(0.1)
                            : Colors.transparent),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSelected
                        ? AppTheme.primaryColor
                        : (isToday
                              ? AppTheme.secondaryColor
                              : Colors.grey.shade300),
                    width: isSelected || isToday ? 1.5 : 0.8,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$dayNum',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: isSelected
                            ? Colors.white
                            : (isToday
                                  ? AppTheme.secondaryColor
                                  : AppTheme.textPrimaryColor),
                      ),
                    ),
                    if (dayAppts.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? Colors.white
                              : AppTheme.primaryColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildMonthlyCalendar(UserModel doctor) {
    final firstDay = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final lastDay = DateTime(_currentMonth.year, _currentMonth.month + 1, 0);
    final daysInMonth = lastDay.day;
    final paddingCells = firstDay.weekday % 7;

    final totalCells = paddingCells + daysInMonth;
    final rowCount = (totalCells / 7).ceil();

    final weekdayNames = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () {
                  setState(() {
                    _currentMonth = DateTime(
                      _currentMonth.year,
                      _currentMonth.month - 1,
                    );
                  });
                },
              ),
              Text(
                DateFormat('MMMM yyyy').format(_currentMonth),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: AppTheme.primaryColor,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: () {
                  setState(() {
                    _currentMonth = DateTime(
                      _currentMonth.year,
                      _currentMonth.month + 1,
                    );
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: weekdayNames
                .map(
                  (w) => Expanded(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Text(
                          w,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: AppTheme.textSecondaryColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: 0.8,
              crossAxisSpacing: 4,
              mainAxisSpacing: 4,
            ),
            itemCount: rowCount * 7,
            itemBuilder: (context, index) {
              if (index < paddingCells || index >= paddingCells + daysInMonth) {
                return Container(
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.grey.shade300, width: 1.2),
                  ),
                );
              }

              final dayNum = index - paddingCells + 1;
              final cellDate = DateTime(
                _currentMonth.year,
                _currentMonth.month,
                dayNum,
              );
              final isToday =
                  cellDate.year == DateTime.now().year &&
                  cellDate.month == DateTime.now().month &&
                  cellDate.day == DateTime.now().day;
              final isSelected =
                  cellDate.year == _filterDate.year &&
                  cellDate.month == _filterDate.month &&
                  cellDate.day == _filterDate.day;

              final dateStr = DateFormat('dd/MM/yyyy').format(cellDate);
              final dayAppts = _appointments.where((a) {
                final s = a.status.trim().toLowerCase();
                return a.doctorName == doctor.fullname &&
                    a.appointmentDate == dateStr &&
                    a.status != 'Cancelled' &&
                    s != 'admitted' &&
                    s != 'admission requested';
              }).toList()..sort(_compareAppointmentTime);

              return InkWell(
                onTap: () {
                  setState(() {
                    _filterDate = cellDate;
                  });
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.primaryColor.withOpacity(0.04)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isSelected
                          ? AppTheme.primaryColor
                          : isToday
                          ? AppTheme.secondaryColor
                          : Colors.grey.shade400,
                      width: isSelected || isToday ? 2.0 : 1.2,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 3, 4, 2),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              dayNum.toString(),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                                color: isSelected
                                    ? AppTheme.primaryColor
                                    : isToday
                                    ? AppTheme.secondaryColor
                                    : AppTheme.textPrimaryColor,
                              ),
                            ),
                            if (dayAppts.isNotEmpty)
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryColor.withOpacity(
                                      0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${dayAppts.length}',
                                    style: const TextStyle(
                                      fontSize: 8,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primaryColor,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4.0),
                          child: ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: dayAppts.length > 3
                                ? 4
                                : dayAppts.length,
                            itemBuilder: (context, aIdx) {
                              if (dayAppts.length > 3 && aIdx == 3) {
                                return InkWell(
                                  onTap: () => _showMoreAppointmentsDialog(
                                    cellDate,
                                    dayAppts,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '+${dayAppts.length - 3} More',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        color: AppTheme.primaryColor,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                );
                              }
                              final a = dayAppts[aIdx];
                              final darkBg = getDarkStatusBg(a.status);
                              return Container(
                                margin: const EdgeInsets.only(bottom: 2),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: darkBg,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                child: RichText(
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text:
                                            '${a.appointmentTime.split(' ')[0]} ',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                          fontFamily: AppTheme.fontFamily,
                                        ),
                                      ),
                                      TextSpan(
                                        text: a.patientName,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.white,
                                          fontFamily: AppTheme.fontFamily,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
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
    );
  }

  bool _isSlotInPast(String slotTime, DateTime date) {
    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final filterDay = DateTime(date.year, date.month, date.day);

    if (filterDay.isBefore(todayDate)) {
      return true;
    }
    if (filterDay.isAfter(todayDate)) {
      return false;
    }

    try {
      final timeParts = slotTime.split(' ');
      final hms = timeParts[0].split(':');
      int hour = int.parse(hms[0]);
      int minute = hms.length > 1 ? int.parse(hms[1]) : 0;
      if (timeParts.length > 1) {
        if (timeParts[1].toUpperCase() == 'PM' && hour < 12) hour += 12;
        if (timeParts[1].toUpperCase() == 'AM' && hour == 12) hour = 0;
      }

      final slotDateTime = DateTime(now.year, now.month, now.day, hour, minute);
      return slotDateTime.isBefore(now);
    } catch (e) {
      return false;
    }
  }

  Widget _buildSlotsPanel(
    bool isMobile,
    List<String> slots,
    bool isDocAvailable,
  ) {
    if (!isDocAvailable) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.event_busy_outlined,
                size: 56,
                color: Colors.orange,
              ),
              const SizedBox(height: 12),
              Text(
                'Dr. ${_selectedFilterDoctor?.fullname ?? ""} is on leave or not available on ${DateFormat('dd/MM/yyyy').format(_filterDate)}.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textSecondaryColor,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (slots.isEmpty) {
      return const Center(child: Text('No slots configured for this doctor.'));
    }

    final effectiveQuery = _slotSearchQuery.trim().isNotEmpty
        ? _slotSearchQuery.trim().toLowerCase()
        : _searchQuery.trim().toLowerCase();

    final sessionFiltered = slots;

    final displaySlots = sessionFiltered.where((s) {
      final appt = _getAppointmentInSlot(
        _selectedFilterDoctor!,
        s,
        _filterDate,
      );
      if (effectiveQuery.isNotEmpty) {
        if (appt == null) return false;
        final nameMatch = appt.patientName.toLowerCase().contains(
          effectiveQuery,
        );
        final displayIdMatch =
            appt.patientDisplayId?.toLowerCase().contains(effectiveQuery) ??
            false;
        final idMatch = appt.patientId.toString().toLowerCase().contains(
          effectiveQuery,
        );
        final phoneMatch =
            appt.patientPhone?.toLowerCase().contains(effectiveQuery) ?? false;
        return nameMatch || displayIdMatch || idMatch || phoneMatch;
      }
      return appt != null || !_isSlotInPast(s, _filterDate);
    }).toList();

    final slotsContent = displaySlots.isEmpty
        ? Padding(
            padding: const EdgeInsets.all(24.0),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (effectiveQuery.isNotEmpty) ...[
                    const Icon(
                      Icons.person_search_outlined,
                      size: 40,
                      color: AppTheme.textSecondaryColor,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No booked slots matching "$effectiveQuery"',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.textSecondaryColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ] else ...[
                    const Text(
                      'No slots available.',
                      style: TextStyle(
                        color: AppTheme.textSecondaryColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          )
        : GridView.builder(
            shrinkWrap: isMobile,
            physics: isMobile
                ? const NeverScrollableScrollPhysics()
                : const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 8),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: isMobile ? 0.92 : 1.35,
              crossAxisSpacing: isMobile ? 10 : 12,
              mainAxisSpacing: isMobile ? 10 : 12,
            ),
            itemCount: displaySlots.length,
            itemBuilder: (context, idx) {
              final slot = displaySlots[idx];
              final appt = _getAppointmentInSlot(
                _selectedFilterDoctor!,
                slot,
                _filterDate,
              );

              if (appt != null) {
                return _buildBookedSlotCard(appt, isMobile: isMobile);
              } else {
                return _buildAvailableSlotCard(
                  _selectedFilterDoctor!,
                  slot,
                  isMobile: isMobile,
                );
              }
            },
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: Row(
            children: [
              const Icon(
                Icons.access_time_filled,
                size: 18,
                color: AppTheme.primaryColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Slots for ${DateFormat('dd MMM yyyy').format(_filterDate)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ),
            ],
          ),
        ),
        // Doctor Consultation Hours Banner
        () {
          final doc = _selectedFilterDoctor;
          if (doc == null) return const SizedBox.shrink();

          String hoursText = '';
          if (doc.slotStartTime != null &&
              doc.slotStartTime!.trim().isNotEmpty &&
              doc.slotEndTime != null &&
              doc.slotEndTime!.trim().isNotEmpty) {
            hoursText = '${doc.slotStartTime} - ${doc.slotEndTime}';
          } else if (doc.morningStartTime != null &&
              doc.morningStartTime!.trim().isNotEmpty &&
              doc.morningEndTime != null &&
              doc.morningEndTime!.trim().isNotEmpty) {
            hoursText = '${doc.morningStartTime} - ${doc.morningEndTime}';
            if (doc.eveningStartTime != null &&
                doc.eveningStartTime!.trim().isNotEmpty &&
                doc.eveningEndTime != null &&
                doc.eveningEndTime!.trim().isNotEmpty) {
              hoursText += ' & ${doc.eveningStartTime} - ${doc.eveningEndTime}';
            }
          }

          if (hoursText.isEmpty) {
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.amber.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 16,
                    color: Colors.amber.shade800,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Doctor has not configured consultation hours.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.amber.shade900,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          String durationText = '';
          if (doc.slotDuration != null && doc.slotDuration!.trim().isNotEmpty) {
            final digits = RegExp(
              r'\d+',
            ).firstMatch(doc.slotDuration!)?.group(0);
            if (digits != null) {
              durationText = '$digits min slots';
            }
          }

          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.07),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.primaryColor.withOpacity(0.2)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(
                    Icons.access_time_filled,
                    size: 15,
                    color: AppTheme.primaryColor,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Consultation Hours: $hoursText',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                      if (durationText.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            durationText,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }(),
        Container(
          height: 38,
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppTheme.borderColor),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              const Icon(
                Icons.search_rounded,
                size: 16,
                color: AppTheme.textSecondaryColor,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: TextField(
                  controller: _slotSearchCtrl,
                  onChanged: (v) => setState(() => _slotSearchQuery = v),
                  decoration: const InputDecoration(
                    hintText: 'Search patient by name or ID...',
                    hintStyle: TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondaryColor,
                    ),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    isDense: true,
                  ),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textPrimaryColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (_slotSearchQuery.isNotEmpty)
                GestureDetector(
                  onTap: () {
                    _slotSearchCtrl.clear();
                    setState(() => _slotSearchQuery = '');
                  },
                  child: const Icon(
                    Icons.cancel,
                    size: 16,
                    color: AppTheme.textSecondaryColor,
                  ),
                ),
            ],
          ),
        ),
        if (isMobile) slotsContent else Expanded(child: slotsContent),
      ],
    );
  }

  Widget _buildBookedSlotCard(AppointmentModel appt, {bool isMobile = false}) {
    final statusColor = AppTheme.getStatusTextColor(appt.status);
    final statusBg = AppTheme.getStatusBgColor(appt.status);
    final isRescheduled = appt.isRescheduled;
    final bool hasVitals =
        appt.bloodPressureSystolic != null && appt.temperature != null;
    final apptDt = DateFormatter.toDateTime(appt.appointmentDate);
    final bool isFuture =
        apptDt != null &&
        DateTime(apptDt.year, apptDt.month, apptDt.day).isAfter(
          DateTime(
            DateTime.now().year,
            DateTime.now().month,
            DateTime.now().day,
          ),
        );

    final tokenBadge = appt.tokenNumber != null
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: AppTheme.primaryColor.withOpacity(0.3)),
            ),
            child: Text(
              'T#${appt.tokenNumber}',
              style: const TextStyle(
                color: AppTheme.primaryColor,
                fontSize: 9,
                fontWeight: FontWeight.bold,
              ),
            ),
          )
        : null;

    final statusBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: statusBg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        appt.status,
        style: TextStyle(
          color: statusColor,
          fontSize: 9,
          fontWeight: FontWeight.bold,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: statusColor.withOpacity(0.3), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: statusColor.withOpacity(0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Card Header with Slot Time and Status
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: 8,
              vertical: isMobile ? 6 : 8,
            ),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.08),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: isMobile
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time,
                            size: 12,
                            color: AppTheme.textPrimaryColor,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              appt.appointmentTime,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 11.5,
                                color: AppTheme.textPrimaryColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (tokenBadge != null) tokenBadge,
                          statusBadge,
                        ],
                      ),
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.access_time,
                              size: 12,
                              color: AppTheme.textPrimaryColor,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                appt.appointmentTime,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                  color: AppTheme.textPrimaryColor,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      if (tokenBadge != null) ...[
                        tokenBadge,
                        const SizedBox(width: 4),
                      ],
                      statusBadge,
                    ],
                  ),
          ),

          // Card Body
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 10.0 : 12.0,
                vertical: isMobile ? 8.0 : 12.0,
              ),
              child: SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            appt.patientName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: AppTheme.textPrimaryColor,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isRescheduled)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF3E8FF),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: const Text(
                              'Resched',
                              style: TextStyle(
                                color: Color(0xFF9333EA),
                                fontSize: 8,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      appt.patientDisplayId ?? 'ID: ${appt.patientId}',
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppTheme.textSecondaryColor,
                        fontFamily: 'monospace',
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (appt.patientPhone != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        appt.patientPhone!,
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppTheme.textMutedColor,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: appt.isFollowup
                                ? const Color(0xFFE8F5E9)
                                : const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: appt.isFollowup
                                  ? const Color(0xFF81C784)
                                  : const Color(0xFF93C5FD),
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            appt.isFollowup
                                ? 'Follow-up'
                                : '₹${(appt.consultationFee ?? 300).toStringAsFixed(0)}',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              color: appt.isFollowup
                                  ? AppTheme.secondaryColor
                                  : AppTheme.primaryColor,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color:
                                (appt.billingPaymentStatus?.toLowerCase() ==
                                        'paid' ||
                                    appt.billingPaymentStatus?.toLowerCase() ==
                                        'settled' ||
                                    appt.isFollowup)
                                ? const Color(0xFFE8F5E9)
                                : const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color:
                                  (appt.billingPaymentStatus?.toLowerCase() ==
                                          'paid' ||
                                      appt.billingPaymentStatus
                                              ?.toLowerCase() ==
                                          'settled' ||
                                      appt.isFollowup)
                                  ? const Color(0xFF81C784)
                                  : const Color(0xFFFDE68A),
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            appt.isFollowup
                                ? 'Free / Settled'
                                : (appt.billingPaymentStatus ?? 'Unpaid'),
                            style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w600,
                              color:
                                  (appt.billingPaymentStatus?.toLowerCase() ==
                                          'paid' ||
                                      appt.billingPaymentStatus
                                              ?.toLowerCase() ==
                                          'settled' ||
                                      appt.isFollowup)
                                  ? const Color(0xFF2E7D32)
                                  : const Color(0xFFD97706),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Action Toolbar at Bottom
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFFF1F5F9))),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              reverse: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _buildCardAction(
                    Icons.visibility_outlined,
                    'View',
                    const Color(0xFF065D96),
                    () {
                      _openViewDetailsDialog(appt);
                    },
                  ),
                  const SizedBox(width: 4),
                  if (appt.status == 'Confirmed' ||
                      appt.status == 'Scheduled') ...[
                    _buildCardAction(
                      Icons.how_to_reg_outlined,
                      'Check In',
                      const Color(0xFF0F766E),
                      () {
                        _checkInAppointment(appt);
                      },
                    ),
                    const SizedBox(width: 4),
                  ],
                  if (appt.status == 'Checked In' ||
                      appt.status == 'Checked-in') ...[
                    _buildCardAction(
                      Icons.monitor_heart_outlined,
                      'Vitals',
                      const Color(0xFF79B649),
                      () {
                        _checkInAppointment(appt);
                      },
                    ),
                    const SizedBox(width: 4),
                  ],
                  if (Provider.of<AuthProvider>(
                            context,
                            listen: false,
                          ).user?.role.toLowerCase() !=
                          'nurse' &&
                      appt.status == 'Waiting') ...[
                    _buildCardAction(
                      Icons.meeting_room_outlined,
                      'Start Consult',
                      AppTheme.primaryColor,
                      () {
                        _startConsultation(appt);
                      },
                    ),
                    const SizedBox(width: 4),
                  ],
                  if (Provider.of<AuthProvider>(
                            context,
                            listen: false,
                          ).user?.role.toLowerCase() !=
                          'nurse' &&
                      appt.status != 'Cancelled') ...[
                    _buildCardAction(
                      (appt.billingPaymentStatus == 'Paid' ||
                              appt.consultationFee == 0)
                          ? Icons.receipt_long_outlined
                          : Icons.payment_outlined,
                      (appt.billingPaymentStatus == 'Paid' ||
                              appt.consultationFee == 0)
                          ? 'Receipt'
                          : 'Collect Fee',
                      (appt.billingPaymentStatus == 'Paid' ||
                              appt.consultationFee == 0)
                          ? const Color(0xFF16A34A)
                          : const Color(0xFFD97706),
                      () {
                        BillingReceiptDialog.show(
                          context,
                          appointmentId: appt.id,
                          onPaymentSuccess: _fetchData,
                        );
                      },
                    ),
                    const SizedBox(width: 4),
                  ],
                  if (appt.status == 'Confirmed' ||
                      appt.status == 'Scheduled' ||
                      appt.status == 'Checked In' ||
                      appt.status == 'Checked-in') ...[
                    _buildCardAction(
                      Icons.cancel_outlined,
                      'Cancel',
                      const Color(0xFFE53E3E),
                      () {
                        _cancelAppointment(appt);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardAction(
    IconData icon,
    String label,
    Color color,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvailableSlotCard(
    UserModel doctor,
    String slotTime, {
    bool isMobile = false,
  }) {
    return InkWell(
      onTap: () => _openBookingDialog(doctor, slotTime),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Colors.green.shade200,
            style: BorderStyle.solid,
            width: 1.0,
          ),
        ),
        padding: EdgeInsets.all(isMobile ? 12 : 16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.access_time,
                  size: 14,
                  color: AppTheme.textSecondaryColor,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    slotTime,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: AppTheme.textPrimaryColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            SizedBox(height: isMobile ? 8 : 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add, size: 12, color: Colors.green.shade700),
                  const SizedBox(width: 4),
                  Text(
                    'Available',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.green.shade700,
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

  // --- 2. HOSPITAL VIEW MODE ---
  Widget _buildHospitalDepartmentFilterBar(bool isMobile) {
    final deptSet = <String>{};
    for (final doc in _doctors) {
      if (doc.specialization != null && doc.specialization!.trim().isNotEmpty) {
        deptSet.add(doc.specialization!.trim());
      }
    }
    for (final d in _departments) {
      if (d.trim().isNotEmpty) deptSet.add(d.trim());
    }
    final sortedDepts = deptSet.toList()..sort();
    final allDepts = ['All Departments', ...sortedDepts];

    final Map<String, String> deptMap = {};
    for (final dept in allDepts) {
      final count = dept == 'All Departments'
          ? _doctors.length
          : _doctors
                .where(
                  (d) =>
                      d.specialization?.trim().toLowerCase() ==
                      dept.trim().toLowerCase(),
                )
                .length;
      deptMap[dept] = '$dept ($count)';
    }

    final deptDropdown = CustomDropdownSearch(
      label: '',
      hint: 'Filter by Department',
      value: _selectedHospitalDepartment,
      dropdownMap: deptMap,
      height: 40,
      fillColor: Colors.white,
      borderColor: AppTheme.borderColor,
      onChanged: (val) {
        if (val != null) {
          setState(() {
            _selectedHospitalDepartment = val;
          });
        }
      },
    );

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 24,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        border: Border(
          top: BorderSide(
            color: AppTheme.borderColor.withOpacity(0.6),
            width: 1,
          ),
          bottom: BorderSide(
            color: AppTheme.borderColor.withOpacity(0.6),
            width: 1,
          ),
        ),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildSearchInput(
                  searchHint: 'Search doctors by name, ID, or department...',
                ),
                const SizedBox(height: 10),
                deptDropdown,
              ],
            )
          : Row(
              children: [
                SizedBox(width: 280, child: deptDropdown),
                const Spacer(),
                SizedBox(
                  width: 320,
                  child: _buildSearchInput(
                    searchHint: 'Search doctors by name, ID, or department...',
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildHospitalView(bool isMobile) {
    if (_doctors.isEmpty) {
      return const Center(
        child: Text(
          'No active doctors.',
          style: TextStyle(color: AppTheme.textSecondaryColor),
        ),
      );
    }

    final query = _searchQuery.trim().toLowerCase();
    final filteredDoctors = _doctors.where((doc) {
      if (_selectedHospitalDepartment != 'All Departments') {
        final docSpec = doc.specialization?.trim().toLowerCase() ?? '';
        if (docSpec != _selectedHospitalDepartment.trim().toLowerCase()) {
          return false;
        }
      }
      if (query.isEmpty) return true;
      final nameMatches = doc.fullname.toLowerCase().contains(query);
      final idMatches =
          doc.staffUniqueId?.toLowerCase().contains(query) ?? false;
      final specMatches =
          doc.specialization?.toLowerCase().contains(query) ?? false;
      return nameMatches || idMatches || specMatches;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHospitalDepartmentFilterBar(isMobile),
        Expanded(
          child: filteredDoctors.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(32.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.search_off_rounded,
                          size: 48,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _selectedHospitalDepartment != 'All Departments'
                              ? 'No doctors found in "$_selectedHospitalDepartment"${query.isNotEmpty ? ' matching "$_searchQuery"' : ''}'
                              : 'No doctors matching "$_searchQuery"',
                          style: const TextStyle(
                            color: AppTheme.textSecondaryColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: () {
                            setState(() {
                              _searchCtrl.clear();
                              _searchQuery = '';
                              _selectedHospitalDepartment = 'All Departments';
                            });
                          },
                          icon: const Icon(Icons.refresh, size: 16),
                          label: const Text('Reset Filters'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryColor,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : GridView.builder(
                  padding: EdgeInsets.all(isMobile ? 16 : 24),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: isMobile ? 1 : 3,
                    childAspectRatio: isMobile ? 1.5 : 1.7,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                  ),
                  itemCount: filteredDoctors.length,
                  itemBuilder: (context, idx) {
                    final doc = filteredDoctors[idx];
                    final slots = _generateSlotsForDoctor(doc);
                    final bool isAvailable = _isDoctorAvailableOnDate(
                      doc,
                      _filterDate,
                    );

                    // Calculate stats
                    int total = slots.length;
                    int booked = 0;
                    int expired = 0;
                    for (var s in slots) {
                      if (_getAppointmentInSlot(doc, s, _filterDate) != null) {
                        booked++;
                      } else if (_isSlotInPast(s, _filterDate)) {
                        expired++;
                      }
                    }
                    int available = total - booked - expired;
                    if (available < 0) available = 0;

                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: AppTheme.borderColor.withOpacity(0.8),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  backgroundColor: AppTheme.primaryColor
                                      .withOpacity(0.1),
                                  radius: 20,
                                  child: Text(
                                    doc.fullname[0].toUpperCase(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primaryColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        doc.fullname,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          color: AppTheme.textPrimaryColor,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        doc.specialization ??
                                            'General Medicine',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.primaryColor,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Timing: ${doc.slotStartTime ?? "--"} - ${doc.slotEndTime ?? "--"}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTheme.textSecondaryColor,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const Spacer(),
                            if (!isAvailable) ...[
                              const Center(
                                child: Padding(
                                  padding: EdgeInsets.symmetric(vertical: 4.0),
                                  child: Text(
                                    'Unavailable Today',
                                    style: TextStyle(
                                      color: Colors.redAccent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ] else ...[
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  _buildMiniStat(
                                    'Total Slots',
                                    total.toString(),
                                    Colors.blue,
                                  ),
                                  _buildMiniStat(
                                    'Booked',
                                    booked.toString(),
                                    Colors.orange,
                                  ),
                                  _buildMiniStat(
                                    'Available',
                                    available.toString(),
                                    Colors.green,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              LinearProgressIndicator(
                                value: total > 0 ? (booked / total) : 0,
                                backgroundColor: Colors.grey.shade100,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  AppTheme.primaryColor.withOpacity(0.8),
                                ),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ],
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () {
                                      setState(() {
                                        _selectedFilterDoctor = doc;
                                        _currentViewMode = 'Doctor View';
                                      });
                                      if (widget.onViewModeChanged != null) {
                                        widget.onViewModeChanged!(
                                          'Doctor View',
                                        );
                                      }
                                    },
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                      side: const BorderSide(
                                        color: AppTheme.primaryColor,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: const Text(
                                      'View Schedule',
                                      style: TextStyle(
                                        fontSize: 11,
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
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildMiniStat(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 9, color: AppTheme.textMutedColor),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  // --- 3. COMBO VIEW MODE ---
  Widget _buildComboView(bool isMobile) {
    // Group appointments by department for the selected date
    final dateStr1 = DateFormat('dd/MM/yyyy').format(_filterDate);
    final dateStr2 = DateFormat('yyyy-MM-dd').format(_filterDate);

    final targetAppts = _appointments.where((a) {
      final s = a.status.trim().toLowerCase();
      if (s == 'admitted' || s == 'admission requested') return false;
      String apptDate = a.appointmentDate;
      if (apptDate.contains('T')) {
        apptDate = apptDate.split('T')[0];
      }
      final dateMatch = apptDate == dateStr1 || apptDate == dateStr2;
      if (!dateMatch) return false;

      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase().trim();
        return a.patientName.toLowerCase().contains(q) ||
            a.patientId.toString().toLowerCase().contains(q) ||
            (a.patientDisplayId?.toLowerCase().contains(q) ?? false) ||
            (a.patientPhone?.toLowerCase().contains(q) ?? false) ||
            a.doctorName.toLowerCase().contains(q) ||
            (a.doctorDisplayId?.toLowerCase().contains(q) ?? false) ||
            a.department.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    if (targetAppts.isEmpty) {
      return const Center(
        child: Text(
          'No appointments found.',
          style: TextStyle(color: AppTheme.textSecondaryColor),
        ),
      );
    }

    // Grouping
    final Map<String, List<AppointmentModel>> grouped = {};
    for (var a in targetAppts) {
      final dept = a.department.isEmpty ? 'General' : a.department;
      grouped.putIfAbsent(dept, () => []).add(a);
    }

    return ListView(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
      children: grouped.entries.map((entry) {
        final dept = entry.key;
        final list = entry.value;

        return Card(
          margin: const EdgeInsets.only(bottom: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: AppTheme.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                color: AppTheme.primaryColor.withOpacity(0.04),
                child: Row(
                  children: [
                    const Icon(
                      Icons.business,
                      size: 18,
                      color: AppTheme.primaryColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '$dept (${list.length})',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: list.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, idx) {
                  final a = list[idx];
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    title: Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          a.patientName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          '(${a.patientDisplayId ?? "ID: " + a.patientId.toString()})',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSecondaryColor,
                          ),
                        ),
                      ],
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4.0),
                      child: Text(
                        'Time: ${a.appointmentTime} | Doctor: Dr. ${a.doctorName} | Type: ${a.appointmentType}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMutedColor,
                        ),
                      ),
                    ),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.getStatusBgColor(a.status),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        a.status,
                        style: TextStyle(
                          color: AppTheme.getStatusTextColor(a.status),
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
