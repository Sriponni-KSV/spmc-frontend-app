import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/routes/route_constants.dart';
import '../widgets/custom_dropdown_search.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../utils/app_theme.dart';
import '../utils/app_localizations.dart';
import '../models/patient_model.dart';
import '../models/user_model.dart';
import '../models/appointment_model.dart';
import '../controllers/patient_controller.dart';
import '../controllers/admin_controller.dart';
import '../controllers/appointment_controller.dart';
import '../widgets/appointment_details_dialog.dart';
import '../widgets/check_in_vitals_dialog.dart';
import '../widgets/billing_receipt_dialog.dart';
import '../utils/discard_dialog_helper.dart';
import 'mocdoc_appointments_view.dart';
import '../utils/date_formatter.dart';
import '../utils/tamil_transliteration_helper.dart';
import '../providers/language_provider.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';

class AppointmentsView extends StatefulWidget {
  final bool startWithBookingForm;
  final PatientModel? initialPatient;
  final UserModel? initialDoctor;
  final String? initialViewMode;
  final String? initialFilterDate;

  const AppointmentsView({
    super.key,
    this.startWithBookingForm = false,
    this.initialPatient,
    this.initialDoctor,
    this.initialViewMode,
    this.initialFilterDate,
  });

  @override
  State<AppointmentsView> createState() => _AppointmentsViewState();
}

class _AppointmentsViewState extends State<AppointmentsView> {
  String _currentViewMode = 'Table';
  String _selectedStatus = 'All Status';
  int _currentPage = 0;
  final int _itemsPerPage = 10;
  String _searchQuery = '';
  final TextEditingController _apptSearchController = TextEditingController();
  DateTime? _filterDate = DateTime.now();
  String? _selectedApptType;
  final List<String> _apptTypes = [
    'Routine',
    'Follow Up',
    'New Visit',
    'Scheduled',
    'Emergency',
    'Home Visit',
  ];
  bool _isBookingAppointment = false;

  // Form Selections
  PatientModel? _selectedPatient;
  String? _selectedDept;
  UserModel? _selectedDoctor;
  String? _selectedTime;
  DateTime? _bookingDate;

  final TextEditingController _bpSystolicController = TextEditingController();
  final TextEditingController _bpDiastolicController = TextEditingController();
  final TextEditingController _sugarController = TextEditingController();
  final TextEditingController _tempController = TextEditingController();
  final TextEditingController _dateController = TextEditingController(text: '');
  final TextEditingController _reasonController = TextEditingController();

  // Live Data
  final PatientController _patientController = PatientController();
  final AdminController _adminController = AdminController();
  final AppointmentController _appointmentController = AppointmentController();

  List<PatientModel> _patients = [];
  List<UserModel> _doctors = [];
  List<AppointmentModel> _appointments = [];
  List<String> _departments = [];
  List<String> _availableSlots = [];
  final int _intervalMinutes = 30; // Set to 15 or 30
  bool _isLoadingData = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.initialViewMode != null) {
      _currentViewMode = _normalizeViewMode(widget.initialViewMode!);
    }
    if (widget.initialFilterDate != null &&
        widget.initialFilterDate!.isNotEmpty) {
      final parsed = DateTime.tryParse(widget.initialFilterDate!);
      if (parsed != null) {
        _filterDate = parsed;
      }
    }
    if (widget.startWithBookingForm || widget.initialPatient != null) {
      _isBookingAppointment = true;
      if (widget.initialPatient != null) {
        _selectedPatient = widget.initialPatient;
      }
      if (widget.initialDoctor != null) {
        _selectedDoctor = widget.initialDoctor;
      }
    }
    _fetchData();
    _reasonController.addListener(() {
      setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant AppointmentsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialFilterDate != oldWidget.initialFilterDate &&
        widget.initialFilterDate != null &&
        widget.initialFilterDate!.isNotEmpty) {
      final parsed = DateTime.tryParse(widget.initialFilterDate!);
      if (parsed != null) {
        setState(() => _filterDate = parsed);
      }
    }
    if ((widget.startWithBookingForm != oldWidget.startWithBookingForm &&
            widget.startWithBookingForm) ||
        (widget.initialPatient != oldWidget.initialPatient &&
            widget.initialPatient != null) ||
        (widget.initialDoctor != oldWidget.initialDoctor &&
            widget.initialDoctor != null)) {
      setState(() {
        _isBookingAppointment = true;
        if (widget.initialPatient != null) {
          _selectedPatient = widget.initialPatient;
        }
        if (widget.initialDoctor != null) {
          _selectedDoctor = widget.initialDoctor;
        }
      });
    } else if (oldWidget.startWithBookingForm && !widget.startWithBookingForm) {
      setState(() {
        _isBookingAppointment = false;
        _clearSelections();
      });
    }
  }

  String _normalizeViewMode(String mode) {
    if (mode.contains('Hospital')) return 'Hospital';
    if (mode.contains('Doctor')) return 'Doctor';
    if (mode.contains('Both') || mode.contains('Combo')) return 'Both';
    return 'Table';
  }

  String _getTranslatedApptType(String? type) {
    if (type == null || type.trim().isEmpty) return '';
    switch (type.toLowerCase().trim()) {
      case 'routine':
        return context.tr('appt_type_routine', fallback: 'Routine');
      case 'follow up':
        return context.tr('appt_type_follow_up', fallback: 'Follow Up');
      case 'new visit':
        return context.tr('appt_type_new_visit', fallback: 'New Visit');
      case 'scheduled':
        return context.tr('appt_type_scheduled', fallback: 'Scheduled');
      case 'emergency':
        return context.tr('appt_type_emergency', fallback: 'Emergency');
      case 'home visit':
        return context.tr('appt_type_home_visit', fallback: 'Home Visit');
      default:
        return type;
    }
  }

  String _getTranslatedDepartment(String dept) {
    switch (dept.toLowerCase().trim()) {
      case 'general medicine':
        return context.tr('dept_gen_medicine', fallback: 'General Medicine');
      case 'cardiology':
        return context.tr('dept_cardiology', fallback: 'Cardiology');
      case 'pediatrics':
        return context.tr('dept_pediatrics', fallback: 'Pediatrics');
      case 'orthopedics':
        return context.tr('dept_orthopedics', fallback: 'Orthopedics');
      case 'dermatology':
        return context.tr('dept_dermatology', fallback: 'Dermatology');
      case 'gynecology':
        return context.tr('dept_gynecology', fallback: 'Gynecology');
      case 'neurology':
        return context.tr('dept_neurology', fallback: 'Neurology');
      case 'ent':
        return context.tr('dept_ent', fallback: 'ENT');
      case 'ophthalmology':
        return context.tr('dept_ophthalmology', fallback: 'Ophthalmology');
      case 'dental':
        return context.tr('dept_dental', fallback: 'Dental');
      case 'psychiatry':
        return context.tr('dept_psychiatry', fallback: 'Psychiatry');
      case 'general surgery':
      case 'surgery':
        return context.tr('dept_surgery', fallback: 'General Surgery');
      default:
        return dept;
    }
  }

  String _getTranslatedStatus(String status) {
    final s = status.toLowerCase().replaceAll('-', ' ').replaceAll('_', ' ').trim();
    switch (s) {
      case 'confirmed':
        return context.tr('status_confirmed', fallback: 'Confirmed');
      case 'checked in':
        return context.tr('status_checked_in', fallback: 'Checked In');
      case 'waiting':
        return context.tr('status_waiting', fallback: 'Waiting');
      case 'in consultation':
        return context.tr('status_in_consultation', fallback: 'In Consultation');
      case 'completed':
        return context.tr('status_completed', fallback: 'Completed');
      case 'no show':
        return context.tr('status_no_show', fallback: 'No Show');
      case 'cancelled':
        return context.tr('status_cancelled', fallback: 'Cancelled');
      default:
        return status;
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _apptSearchController.dispose();
    super.dispose();
  }

  Future<void> _fetchData() async {
    setState(() {
      _isLoadingData = true;
      _errorMessage = null;
    });
    try {
      final patients = await _patientController.fetchPatients();
      final doctors = await _adminController.fetchStaff(role: 'Doctor');
      final appointments = await _appointmentController.fetchAppointments();
      final specializations = await _adminController.fetchSpecializations();
      if (!mounted) return;
      setState(() {
        _patients = patients;
        _doctors = doctors.where((d) {
          if (d.status.toLowerCase() != 'active') return false;
          final dp = d.doctorProfile;
          if (dp == null) return false;
          if (dp.slotStartTime == null || dp.slotStartTime!.trim().isEmpty) return false;
          if (dp.slotEndTime == null || dp.slotEndTime!.trim().isEmpty) return false;
          if (dp.slotDuration == null || dp.slotDuration!.trim().isEmpty) return false;
          if (dp.availableDays == null || dp.availableDays!.isEmpty) return false;
          return true;
        }).toList();
        _appointments = appointments;
        final activeDoctorSpecializations = _doctors
            .map((d) => d.specialization)
            .where((s) => s != null)
            .toSet();
        _departments = specializations
            .map((e) => e['name'].toString())
            .where((name) => activeDoctorSpecializations.contains(name))
            .toList();

        // Dynamically recalculate available slots if doctor and date are already selected
        if (_selectedDoctor != null && _bookingDate != null) {
          final foundDoctor = _doctors.where((d) => d.id == _selectedDoctor!.id).toList();
          if (foundDoctor.isNotEmpty) {
            _selectedDoctor = foundDoctor.first;
          }
          final weekDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
          final dayName = weekDays[_bookingDate!.weekday - 1];
          bool isDocAvailable = true;
          if (_selectedDoctor!.availableDays != null &&
              !_selectedDoctor!.availableDays!.contains(dayName)) {
            isDocAvailable = false;
          }
          if (_selectedDoctor!.weeklyOffDays != null &&
              _selectedDoctor!.weeklyOffDays!.contains(dayName)) {
            isDocAvailable = false;
          }
          final dateStr = DateFormat('dd/MM/yyyy').format(_bookingDate!);
          if (_selectedDoctor!.specificLeaveDates != null &&
              _selectedDoctor!.specificLeaveDates!.contains(dateStr)) {
            isDocAvailable = false;
          }
          if (isDocAvailable) {
            _availableSlots = _generateSlotsForDoctor(_selectedDoctor!);
          } else {
            _availableSlots = [];
          }
        } else {
          _availableSlots = [];
        }

        // Set initial patient if provided
        if (widget.initialPatient != null) {
          final found = patients
              .where(
                (p) =>
                    (p.id != null && p.id == widget.initialPatient!.id) ||
                    (p.patientId != null &&
                        p.patientId == widget.initialPatient!.patientId),
              )
              .toList();
          if (found.isNotEmpty) {
            _selectedPatient = found.first;
          }
        }

        // Set initial doctor and department if provided
        if (widget.initialDoctor != null) {
          final foundDoctor = doctors
              .where((d) => d.id == widget.initialDoctor!.id)
              .toList();
          if (foundDoctor.isNotEmpty) {
            _selectedDoctor = foundDoctor.first;
            _selectedDept = _selectedDoctor!.specialization;
          }
        }

        _isLoadingData = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoadingData = false;
      });
    }
  }

  String _formatDate(String dateStr) {
    if (dateStr.isEmpty) return 'N/A';
    try {
      String cleanDate = dateStr.contains('T')
          ? dateStr.split('T')[0]
          : dateStr;
      DateTime? dt;
      try {
        dt = DateFormat('dd/MM/yyyy').parse(cleanDate);
      } catch (_) {
        try {
          dt = DateFormat('yyyy-MM-dd').parse(cleanDate);
        } catch (_) {}
      }

      if (dt == null) return dateStr;
      return DateFormat('dd/MM/yyyy').format(dt);
    } catch (e) {
      return dateStr;
    }
  }

  // Helper to get initials
  String _getInitials(String name) {
    if (name.isEmpty) return '';
    List<String> parts = name.trim().split(' ');
    if (parts.length > 1) {
      return (parts[0][0] + parts[1][0]).toUpperCase();
    }
    return parts[0][0].toUpperCase();
  }

  Future<void> _showVitalsMissingDialog(BuildContext context, AppointmentModel appt) async {
    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.amber, size: 28),
              const SizedBox(width: 8),
              const Text('Vitals Required', style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
          content: const Text(
            'Vitals must be recorded before changing the appointment status to "Waiting". Would you like to enter them now?',
            style: TextStyle(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context); // close alert
                _openVitalsEntryDialog(context, appt);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F766E),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              child: const Text('Enter Vitals Now', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  void _openVitalsEntryDialog(BuildContext context, AppointmentModel appt) {
    final apptDt = DateFormatter.toDateTime(appt.appointmentDate);
    if (apptDt != null) {
      final now = DateTime.now();
      final todayMidnight = DateTime(now.year, now.month, now.day);
      final apptMidnight = DateTime(apptDt.year, apptDt.month, apptDt.day);
      if (apptMidnight.isAfter(todayMidnight)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Vitals collection is disabled for future-dated appointments.'),
            backgroundColor: Color(0xFFB45309),
          ),
        );
        _openViewDetailsDialog(context, appt);
        return;
      }
    }
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AppointmentDetailsDialog(
        appointment: appt,
        editVitalsOnly: true,
        onRefresh: () {
          _fetchData();
        },
      ),
    );
  }

  void _openViewDetailsDialog(BuildContext context, AppointmentModel appt) {
    showDialog(
      context: context,
      builder: (context) => AppointmentDetailsDialog(
        appointment: appt,
        editVitalsOnly: false,
        onRefresh: () {
          _fetchData();
        },
      ),
    );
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
      builder: (ctx) => CheckInVitalsDialog(
        appointment: appt,
        onCompleted: _fetchData,
      ),
    );
  }

  Future<void> _startConsultation(AppointmentModel appt) async {
    final userRole = Provider.of<AuthProvider>(context, listen: false).user?.role ?? '';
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

  Future<void> _checkRequestAvailability(AppointmentModel appt) async {
    try {
      final res = await _appointmentController.checkDoctorAvailability(
        doctorId: appt.doctorId,
        doctorName: appt.doctorName,
        date: appt.appointmentDate,
        time: appt.appointmentTime,
        excludeAppointmentId: appt.id,
      );
      if (!mounted) return;
      final reqSlot = res['requested_slot'] as Map<String, dynamic>?;
      final isAvail = reqSlot?['available'] == true;
      final reason = (reqSlot?['reason'] ?? res['reason'] ?? '').toString();
      final availSlots =
          (res['available_slots'] as List?)?.map((e) => e.toString()).toList() ??
          [];

      await showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Doctor Availability — Dr. ${appt.doctorName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Requested: ${appt.appointmentDate} at ${appt.appointmentTime}'),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isAvail ? Colors.green.shade50 : Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAvail ? 'Available' : 'Unavailable',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isAvail
                            ? Colors.green.shade800
                            : Colors.red.shade800,
                      ),
                    ),
                    if (!isAvail && reason.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        reason,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.red.shade700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (!isAvail) ...[
                const SizedBox(height: 12),
                Text(
                  availSlots.isNotEmpty
                      ? 'Alternative available slots on ${appt.appointmentDate}:'
                      : 'No slots left on ${appt.appointmentDate}. Click "Suggest Slots" to pick another date.',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                if (availSlots.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: availSlots
                        .take(16)
                        .map(
                          (s) => Chip(
                            label: Text(s, style: const TextStyle(fontSize: 11)),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
            ],
          ),
          actions: [
            if (isAvail && appt.status == 'Pending Nurse Review')
              ElevatedButton.icon(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await _confirmPendingRequest(appt);
                },
                icon: const Icon(Icons.check_circle_outline, size: 15),
                label: const Text('Confirm Slot'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade600,
                  foregroundColor: Colors.white,
                ),
              ),
            if (!isAvail)
              ElevatedButton.icon(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await _showSuggestAlternativesDialog(appt);
                },
                icon: const Icon(Icons.schedule_send, size: 15),
                label: const Text('Suggest Slots'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo.shade600,
                  foregroundColor: Colors.white,
                ),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _confirmPendingRequest(AppointmentModel appt) async {
    try {
      await _appointmentController.nurseReviewAppointment(
        appointmentId: appt.id!,
        action: 'confirm',
      );
      await _fetchData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Confirmed ${appt.patientName}\'s appointment.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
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

  Future<void> _showSuggestAlternativesDialog(AppointmentModel appt) async {
    DateTime pickedDate = DateTime.tryParse(appt.appointmentDate) ?? DateTime.now().add(const Duration(days: 1));
    List<String> daySlots = [];
    bool loadingSlots = false;
    final List<Map<String, String>> selectedAlternatives = List<Map<String, String>>.from(
      appt.suggestedSlots.map(
        (s) => {'date': '${s['date'] ?? ''}', 'time': '${s['time'] ?? ''}'},
      ),
    );

    bool initialized = false;

    Future<void> loadSlotsForDate(
      BuildContext dlgCtx,
      StateSetter setDlgState,
      DateTime d,
    ) async {
      if (!dlgCtx.mounted) return;
      setDlgState(() => loadingSlots = true);
      try {
        final dStr = DateFormat('yyyy-MM-dd').format(d);
        final res = await _appointmentController.checkDoctorAvailability(
          doctorId: appt.doctorId,
          doctorName: appt.doctorName,
          date: dStr,
        );
        if (!dlgCtx.mounted) return;
        setDlgState(() {
          daySlots =
              (res['available_slots'] as List?)
                  ?.map((e) => e.toString())
                  .toList() ??
              [];
          loadingSlots = false;
        });
      } catch (_) {
        if (!dlgCtx.mounted) return;
        setDlgState(() {
          daySlots = [];
          loadingSlots = false;
        });
      }
    }

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) {
          if (!initialized) {
            initialized = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              loadSlotsForDate(ctx, setDlgState, pickedDate);
            });
          }
          final pickedDateStr = DateFormat('yyyy-MM-dd').format(pickedDate);

          return AlertDialog(
            title: Text('Suggest Alternative Slots — Dr. ${appt.doctorName}'),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Date: $pickedDateStr',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final now = DateTime.now();
                            final today = DateTime(now.year, now.month, now.day);
                            final lastDate = today.add(const Duration(days: 60));
                            final safeInitial = pickedDate.isBefore(today)
                                ? today
                                : (pickedDate.isAfter(lastDate)
                                    ? lastDate
                                    : pickedDate);
                            final d = await showDatePicker(
                              context: ctx,
                              initialDate: safeInitial,
                              firstDate: today,
                              lastDate: lastDate,
                            );
                            if (d != null) {
                              setDlgState(() => pickedDate = d);
                              await loadSlotsForDate(ctx, setDlgState, d);
                            }
                          },
                          icon: const Icon(Icons.calendar_today, size: 16),
                          label: const Text('Change Date'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (loadingSlots)
                      const LinearProgressIndicator()
                    else if (daySlots.isEmpty)
                      const Text(
                        'No available slots on this date.',
                        style: TextStyle(color: Colors.grey),
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: daySlots.map((slot) {
                          final alreadyAdded = selectedAlternatives.any(
                            (s) => s['date'] == pickedDateStr && s['time'] == slot,
                          );
                          return FilterChip(
                            label: Text(slot),
                            selected: alreadyAdded,
                            onSelected: (sel) {
                              setDlgState(() {
                                if (sel) {
                                  selectedAlternatives.add({
                                    'date': pickedDateStr,
                                    'time': slot,
                                  });
                                } else {
                                  selectedAlternatives.removeWhere(
                                    (s) =>
                                        s['date'] == pickedDateStr &&
                                        s['time'] == slot,
                                  );
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                    if (selectedAlternatives.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'Selected Alternatives to Send:',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: selectedAlternatives
                            .map(
                              (s) => Chip(
                                label: Text('${s['date']} ${s['time']}'),
                                onDeleted: () => setDlgState(
                                  () => selectedAlternatives.remove(s),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: selectedAlternatives.isEmpty
                    ? null
                    : () async {
                        try {
                          await _appointmentController.nurseReviewAppointment(
                            appointmentId: appt.id!,
                            action: 'suggest_alternatives',
                            suggestedSlots: selectedAlternatives,
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                          await _fetchData();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Alternative slots sent to patient.'),
                                backgroundColor: Colors.indigo,
                              ),
                            );
                          }
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(e.toString().replaceAll('Exception: ', '')),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        }
                      },
                child: const Text('Send to Patient'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _rejectPendingRequest(AppointmentModel appt) async {
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject Appointment Request'),
        content: TextField(
          controller: reasonCtrl,
          decoration: const InputDecoration(
            labelText: 'Reason',
            hintText: 'Optional reason for rejection',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _appointmentController.nurseReviewAppointment(
        appointmentId: appt.id!,
        action: 'reject',
        reason: reasonCtrl.text.trim().isEmpty
            ? 'Rejected by Nurse'
            : reasonCtrl.text.trim(),
      );
      await _fetchData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Appointment request rejected and any reserved coins released.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
        );
      }
    }
  }

  // No longer needed: _deptDoctors map


  List<String> _generateSlotsForDoctor(UserModel doctor) {
    int duration = _intervalMinutes;
    if (doctor.slotDuration != null && doctor.slotDuration!.trim().isNotEmpty) {
      final digits = RegExp(r'\d+').firstMatch(doctor.slotDuration!)?.group(0);
      if (digits != null) {
        duration = int.tryParse(digits) ?? _intervalMinutes;
      }
    }
    if (duration <= 0) duration = 30;

    List<String> slots = [];

    // 1. Primary: Doctor's Consultation Hours (slotStartTime to slotEndTime)
    if (doctor.slotStartTime != null && doctor.slotStartTime!.trim().isNotEmpty &&
        doctor.slotEndTime != null && doctor.slotEndTime!.trim().isNotEmpty) {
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
    if (mStartStr != null && mStartStr.trim().isNotEmpty &&
        mEndStr != null && mEndStr.trim().isNotEmpty) {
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
    if (eStartStr != null && eStartStr.trim().isNotEmpty &&
        eEndStr != null && eEndStr.trim().isNotEmpty) {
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

  Widget _buildConsultationHoursBanner() {
    final doc = _selectedDoctor;
    if (doc == null) return const SizedBox.shrink();

    String hoursText = '';
    if (doc.slotStartTime != null && doc.slotStartTime!.trim().isNotEmpty &&
        doc.slotEndTime != null && doc.slotEndTime!.trim().isNotEmpty) {
      hoursText = '${doc.slotStartTime} - ${doc.slotEndTime}';
    } else if (doc.morningStartTime != null && doc.morningStartTime!.trim().isNotEmpty &&
               doc.morningEndTime != null && doc.morningEndTime!.trim().isNotEmpty) {
      hoursText = '${doc.morningStartTime} - ${doc.morningEndTime}';
      if (doc.eveningStartTime != null && doc.eveningStartTime!.trim().isNotEmpty &&
          doc.eveningEndTime != null && doc.eveningEndTime!.trim().isNotEmpty) {
        hoursText += ' & ${doc.eveningStartTime} - ${doc.eveningEndTime}';
      }
    }

    if (hoursText.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.amber.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.amber.shade300),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.info_outline, size: 16, color: Colors.amber.shade800),
            const SizedBox(width: 8),
            Text(
              'Doctor has not configured consultation hours.',
              style: TextStyle(fontSize: 12, color: Colors.amber.shade900),
            ),
          ],
        ),
      );
    }

    String durationText = '';
    if (doc.slotDuration != null && doc.slotDuration!.trim().isNotEmpty) {
      final digits = RegExp(r'\d+').firstMatch(doc.slotDuration!)?.group(0);
      if (digits != null) {
        durationText = '$digits min slots';
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withOpacity(0.07),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.primaryColor.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.access_time_filled, size: 16, color: AppTheme.primaryColor),
          const SizedBox(width: 8),
          Text(
            'Doctor Consultation Hours: $hoursText',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.primaryColor,
            ),
          ),
          if (durationText.isNotEmpty) ...[
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                durationText,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _cleanDoctorName(String? name) {
    if (name == null) return '';
    return name
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'^dr\.?\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r'[\s\u00A0]+'), ' ')
        .trim();
  }

  bool _isSameDoctor(String? d1, String? d2) {
    if (d1 == null || d2 == null) return false;
    final c1 = _cleanDoctorName(d1);
    final c2 = _cleanDoctorName(d2);
    if (c1.isEmpty || c2.isEmpty) return false;
    if (c1 == c2) return true;
    return c1.contains(c2) || c2.contains(c1);
  }

  bool _isSameDate(dynamic date1, dynamic date2) {
    final d1 = DateFormatter.toDateTime(date1);
    final d2 = DateFormatter.toDateTime(date2);
    if (d1 == null || d2 == null) return false;
    return d1.year == d2.year && d1.month == d2.month && d1.day == d2.day;
  }

  String _normalizeTime(String timeStr) {
    String clean = timeStr.trim();
    if (clean.isEmpty) return '';
    clean = clean.replaceAll(RegExp(r'[\s\u00A0]+'), ' ');
    final matchAmPm = RegExp(
      r'^(\d{1,2}):(\d{2})(?::\d{2})?\s*([AP]M)$',
      caseSensitive: false,
    ).firstMatch(clean);
    if (matchAmPm != null) {
      int hour = int.parse(matchAmPm.group(1)!);
      String min = matchAmPm.group(2)!;
      String period = matchAmPm.group(3)!.toUpperCase();
      if (hour == 0) hour = 12;
      return '${hour.toString().padLeft(2, '0')}:$min $period';
    }
    final match24 = RegExp(r'^(\d{1,2}):(\d{2})(?::\d{2})?$').firstMatch(clean);
    if (match24 != null) {
      int hour = int.parse(match24.group(1)!);
      String min = match24.group(2)!;
      String period = hour >= 12 ? 'PM' : 'AM';
      int h12 = hour % 12;
      if (h12 == 0) h12 = 12;
      return '${h12.toString().padLeft(2, '0')}:$min $period';
    }
    try {
      if (clean.toUpperCase().contains('AM') || clean.toUpperCase().contains('PM')) {
        DateTime dt = DateFormat('h:mm a').parse(clean);
        return DateFormat('hh:mm a').format(dt);
      } else {
        DateTime dt = DateFormat('HH:mm').parse(clean);
        return DateFormat('hh:mm a').format(dt);
      }
    } catch (_) {
      return timeStr.trim();
    }
  }

  void _updateAvailableSlots() {
    if (_selectedDoctor == null || _bookingDate == null) {
      setState(() {
        _availableSlots = [];
      });
      return;
    }

    final weekDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final dayName = weekDays[_bookingDate!.weekday - 1];

    // 1. Check if day is available (if doctor specifies availableDays)
    if (_selectedDoctor!.availableDays != null &&
        _selectedDoctor!.availableDays!.isNotEmpty &&
        !_selectedDoctor!.availableDays!.contains(dayName)) {
      setState(() => _availableSlots = []);
      return;
    }

    // 2. Check for weekly off
    if (_selectedDoctor!.weeklyOffDays != null &&
        _selectedDoctor!.weeklyOffDays!.isNotEmpty &&
        _selectedDoctor!.weeklyOffDays!.contains(dayName)) {
      setState(() => _availableSlots = []);
      return;
    }

    // 3. Check for specific leave
    final dateStr = DateFormat('dd/MM/yyyy').format(_bookingDate!);
    if (_selectedDoctor!.specificLeaveDates != null &&
        _selectedDoctor!.specificLeaveDates!.contains(dateStr)) {
      setState(() => _availableSlots = []);
      return;
    }

    setState(() {
      _availableSlots = _generateSlotsForDoctor(_selectedDoctor!);
    });
  }

  bool _isDateSelectable(DateTime date) {
    if (_selectedDoctor == null) return true;

    final weekDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final dayName = weekDays[date.weekday - 1];
    final dateStr = DateFormat('dd/MM/yyyy').format(date);

    bool isAvailable = false;
    if (_selectedDoctor!.availableDays == null ||
        _selectedDoctor!.availableDays!.isEmpty ||
        _selectedDoctor!.availableDays!.contains(dayName)) {
      isAvailable = true;
    }

    if (_selectedDoctor!.weeklyOffDays != null &&
        _selectedDoctor!.weeklyOffDays!.isNotEmpty &&
        _selectedDoctor!.weeklyOffDays!.contains(dayName)) {
      isAvailable = false;
    }

    if (_selectedDoctor!.specificLeaveDates != null &&
        _selectedDoctor!.specificLeaveDates!.contains(dateStr)) {
      isAvailable = false;
    }

    return isAvailable;
  }

  DateTime? _parseSlotDateTime(String timeStr, DateTime date) {
    try {
      final clean = timeStr.trim();
      if (clean.isEmpty) return null;
      final matchAmPm = RegExp(
        r'^(\d{1,2}):(\d{2})(?::\d{2})?\s*([AP]M)$',
        caseSensitive: false,
      ).firstMatch(clean);
      if (matchAmPm != null) {
        int hour = int.parse(matchAmPm.group(1)!);
        final int minute = int.parse(matchAmPm.group(2)!);
        final bool isPm = matchAmPm.group(3)!.toUpperCase() == 'PM';
        if (isPm && hour < 12) hour += 12;
        if (!isPm && hour == 12) hour = 0;
        return DateTime(date.year, date.month, date.day, hour, minute);
      }
      final match24 = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(clean);
      if (match24 != null) {
        final int hour = int.parse(match24.group(1)!);
        final int minute = int.parse(match24.group(2)!);
        return DateTime(date.year, date.month, date.day, hour, minute);
      }
    } catch (_) {}
    return null;
  }

  List<String> _getFilteredTimeSlots() {
    if (_bookingDate == null || _selectedDoctor == null) return [];

    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final bookingDay = DateTime(_bookingDate!.year, _bookingDate!.month, _bookingDate!.day);

    // If selected booking date is in the past, no slots are available
    if (bookingDay.isBefore(todayDate)) {
      return [];
    }

    final bool isToday = bookingDay.isAtSameMomentAs(todayDate);

    List<String> baseSlots = _availableSlots;
    if (baseSlots.isEmpty) {
      baseSlots = _generateSlotsForDoctor(_selectedDoctor!);
    }

    return baseSlots.where((slot) {
      // 1. If booking for today, exclude expired and past-time slots
      if (isToday) {
        final slotStart = _parseSlotDateTime(slot, now);
        if (slotStart != null) {
          // If the slot start time has already passed, exclude it
          if (slotStart.isBefore(now)) {
            return false;
          }
        }
      }

      // 2. Check if already booked
      bool isBooked = _appointments.any((a) {
        if (a.status.toLowerCase() == 'cancelled') return false;
        if (!_isSameDoctor(a.doctorName, _selectedDoctor!.fullname)) {
          return false;
        }
        if (!_isSameDate(a.appointmentDate, _bookingDate)) return false;

        return _normalizeTime(a.appointmentTime) == _normalizeTime(slot);
      });

      if (isBooked) return false;

      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = MediaQuery.of(context).size.width < 900;

    if (_isBookingAppointment) {
      return _buildBookingForm(isMobile);
    }

    if (_currentViewMode != 'Table') {
      final mocdocMode = _currentViewMode == 'Hospital'
          ? 'Hospital View'
          : (_currentViewMode == 'Doctor' ? 'Doctor View' : 'Combo View');

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              isMobile ? 16.0 : 24.0,
              isMobile ? 16.0 : 24.0,
              isMobile ? 16.0 : 24.0,
              0,
            ),
            child: _buildHeader(isMobile),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: MocDocAppointmentsView(
              initialViewMode: mocdocMode,
              hideHeader: true,
              onViewModeChanged: (mode) {
                setState(() {
                  _currentViewMode = _normalizeViewMode(mode);
                });
              },
            ),
          ),
        ],
      );
    }

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 12.0 : 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(isMobile),
          SizedBox(height: isMobile ? 12 : 14),
          _buildStatCards(isMobile),
          SizedBox(height: isMobile ? 12 : 16),
          _buildFilters(isMobile),
          SizedBox(height: isMobile ? 12 : 16),
          _buildAppointmentsTable(isMobile),
        ],
      ),
    );
  }

  Widget _buildBookingForm(bool isMobile) {
    Widget header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Back Link
        InkWell(
          onTap: () {
            setState(() {
              _isBookingAppointment = false;
              _clearSelections();
            });
            final path = GoRouterState.of(context).matchedLocation;
            if (path.startsWith('/nurse')) {
              context.go(AppRoutes.nurseAppointments);
            } else if (path.startsWith('/reception')) {
              context.go(AppRoutes.frontDeskAppointments);
            }
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.arrow_back, size: 16, color: AppTheme.primaryColor),
              const SizedBox(width: 8),
              Text(
                context.tr('back_to_appointments', fallback: 'Back to Appointments'),
                style: const TextStyle(
                  color: AppTheme.primaryColor,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        // Title
        Text(
          context.tr('book_appointment', fallback: 'Book Appointment'),
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimaryColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          context.tr('book_appointment_sub', fallback: 'Schedule a new appointment for a patient'),
          style: const TextStyle(color: AppTheme.textSecondaryColor, fontSize: 14),
        ),
      ],
    );

    if (isMobile) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header,
            const SizedBox(height: 32),
            if (_isLoadingData)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: CircularProgressIndicator(
                    color: AppTheme.primaryColor,
                  ),
                ),
              ),
            if (_errorMessage != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: Colors.red),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 32),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildFormCard(
                  title: '',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildFieldLabel(context.tr('select_patient_req', fallback: 'Select Patient *')),
                      _buildDropdown<PatientModel>(
                        hint: '',
                        value: _selectedPatient,
                        items: _patients,
                        itemLabel: (p) => '${p.name} (${p.patientId ?? "N/A"})',
                        onChanged: (val) =>
                            setState(() => _selectedPatient = val),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                _buildFormCard(
                  title: context.tr('patient_vitals_label', fallback: 'Patient Vitals'),
                  headerExtra: TextButton(
                    onPressed: () {},
                    child: Text(
                      context.tr('collect_vitals', fallback: 'Collect vitals'),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildFieldLabel(context.tr('blood_pressure', fallback: 'Blood Pressure')),
                      Row(
                        children: [
                          Expanded(
                            child: _buildTextField(
                              controller: _bpSystolicController,
                              hint: '120',
                              maxLength: 3,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              validator: (val) {
                                final text = val?.trim() ?? '';
                                if (text.isEmpty) return null;
                                final num = int.tryParse(text);
                                if (num == null) return 'Enter a number';
                                if (num == 0) return 'Cannot be 0';
                                if (num < 90 || num > 300) return 'Must be 90 to 300';
                                return null;
                              },
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8.0),
                            child: Text(
                              '/',
                              style: TextStyle(
                                fontSize: 18,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                          ),
                          Expanded(
                            child: _buildTextField(
                              controller: _bpDiastolicController,
                              hint: '80',
                              maxLength: 3,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              validator: (val) {
                                final text = val?.trim() ?? '';
                                if (text.isEmpty) return null;
                                final num = int.tryParse(text);
                                if (num == null) return 'Enter a number';
                                if (num == 0) return 'Cannot be 0';
                                if (num < 50 || num > 180) return 'Must be 50 to 180';
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildFieldLabel(context.tr('sugar_level_plain', fallback: 'Sugar Level')),
                                _buildTextField(
                                  controller: _sugarController,
                                  hint: '100 mg/dL',
                                  maxLength: 6,
                                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                                  validator: (val) {
                                    final text = val?.trim() ?? '';
                                    if (text.isEmpty) return null;
                                    final num = double.tryParse(text);
                                    if (num == null) return 'Enter a number';
                                    if (num == 0) return 'Cannot be 0';
                                    if (num < 30 || num > 600) return 'Must be 30 to 600';
                                    return null;
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildFieldLabel(context.tr('temperature', fallback: 'Temperature')),
                                _buildTextField(
                                  controller: _tempController,
                                  hint: '98.6°F',
                                  maxLength: 5,
                                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                                  validator: (val) {
                                    final text = val?.trim() ?? '';
                                    if (text.isEmpty) return null;
                                    final num = double.tryParse(text);
                                    if (num == null) return 'Enter a number';
                                    if (num == 0) return 'Cannot be 0';
                                    if (num < 90 || num > 115) return 'Must be 90 to 115';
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
                const SizedBox(height: 24),
                _buildFormCard(
                  title: context.tr('visit_details', fallback: 'Visit Details'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildFieldLabel(context.tr('appointment_type_req', fallback: 'Appointment Type *')),
                      _buildDropdown<String>(
                        hint: context.tr('select_appointment_type', fallback: 'Select Appointment Type'),
                        value: _selectedApptType,
                        items: _apptTypes,
                        itemLabel: (s) => _getTranslatedApptType(s),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty || _selectedApptType == null || _selectedApptType!.trim().isEmpty) {
                            return context.tr('appointment_type_required', fallback: 'Appointment Type is required');
                          }
                          return null;
                        },
                        onChanged: (val) =>
                            setState(() => _selectedApptType = val),
                      ),
                      const SizedBox(height: 16),
                      _buildFieldLabel(context.tr('reason_req', fallback: 'Reason *')),
                      _buildTextField(
                        controller: _reasonController,
                        hint: context.tr('reason_hint', fallback: 'e.g. Regular check-up, fever, etc.'),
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
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                _buildFormCard(
                  title: context.tr('department_doctor', fallback: 'Department & Doctor'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildFieldLabel(context.tr('department_req', fallback: 'Department *')),
                      _buildDropdown<String>(
                        hint: '',
                        value: _selectedDept,
                        items: _departments,
                        itemLabel: (s) => _getTranslatedDepartment(s),
                        onChanged: (val) {
                          if (val != _selectedDept) {
                            setState(() {
                              _selectedDept = val;
                              _selectedDoctor = null;
                              _selectedTime = null;
                            });
                            _updateAvailableSlots();
                          }
                        },
                      ),
                      if (_selectedDept != null) ...[
                        const SizedBox(height: 24),
                        _buildFieldLabel(context.tr('select_doctor_req', fallback: 'Select Doctor *')),
                        const SizedBox(height: 4),
                        SizedBox(
                          height: 76,
                          child:
                              _doctors
                                  .where(
                                    (d) => d.specialization == _selectedDept,
                                  )
                                  .isEmpty
                              ? Center(
                                  child: Text(
                                    context.tr('no_doctors_available', fallback: 'No doctors available'),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: _doctors
                                      .where(
                                        (d) =>
                                            d.specialization == _selectedDept,
                                      )
                                      .length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: 12),
                                  itemBuilder: (context, index) {
                                    final doc = _doctors
                                        .where(
                                          (d) =>
                                              d.specialization == _selectedDept,
                                        )
                                        .toList()[index];
                                    final isSelected = (_selectedDoctor?.id != null && _selectedDoctor?.id == doc.id) ||
                                        (_selectedDoctor?.fullname.trim().toLowerCase() ==
                                            doc.fullname.trim().toLowerCase());
                                    return InkWell(
                                      onTap: () {
                                        setState(() {
                                          _selectedDoctor = doc;
                                          _selectedTime = null;
                                        });
                                        _updateAvailableSlots();
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? const Color(0xFFF0F7FF)
                                              : Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: isSelected
                                                ? const Color(0xFF3B82F6)
                                                : AppTheme.borderColor,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            CircleAvatar(
                                              radius: 12,
                                              backgroundColor: const Color(
                                                0xFF1E40AF,
                                              ),
                                              child: Text(
                                                _getInitials(doc.fullname),
                                                style: const TextStyle(
                                                  fontSize: 8,
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  doc.fullname,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 12,
                                                    color: Color(0xFF2D3748),
                                                  ),
                                                ),
                                                if (doc.staffUniqueId != null && doc.staffUniqueId!.isNotEmpty) ...[
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    doc.staffUniqueId!,
                                                    style: const TextStyle(
                                                      color: AppTheme.textSecondaryColor,
                                                      fontSize: 9,
                                                    ),
                                                  ),
                                                ],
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
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                _buildFormCard(
                  title: context.tr('date_and_time', fallback: 'Date & Time'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildFieldLabel(context.tr('appointment_date_req', fallback: 'Appointment Date *')),
                      TextField(
                        controller: _dateController,
                        readOnly: true,
                        onTap: () async {
                          bool hasAnyAvailable = _selectedDoctor?.availableDays?.isNotEmpty ?? false;
                          DateTime initial = _bookingDate ?? DateTime.now();
                          
                          if (hasAnyAvailable) {
                            for (int i = 0; i < 365; i++) {
                              if (_isDateSelectable(initial)) break;
                              initial = initial.add(const Duration(days: 1));
                            }
                          }

                          DateTime? picked = await showDatePicker(
                            context: context,
                            initialDate: initial,
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(
                              const Duration(days: 365),
                            ),
                            selectableDayPredicate: hasAnyAvailable ? _isDateSelectable : null,
                          );
                          if (picked != null) {
                            setState(() {
                              _bookingDate = picked;
                              _dateController.text = DateFormat(
                                'dd/MM/yyyy',
                              ).format(picked);
                              _selectedTime = null; // Reset time
                            });
                            _updateAvailableSlots();
                          }
                        },
                        decoration: InputDecoration(
                          hintText: 'dd/mm/yyyy',
                          filled: true,
                          fillColor: Colors.white,
                          prefixIcon: const Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                            color: Color(0xFF94A3B8),
                          ),
                          suffixIcon: const Icon(
                            Icons.calendar_month,
                            size: 18,
                            color: Color(0xFF1E293B),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(
                              color: AppTheme.borderColor,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide: const BorderSide(
                              color: AppTheme.primaryColor,
                              width: 1.5,
                            ),
                          ),
                        ),
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                      if (_bookingDate != null) ...[
                        const SizedBox(height: 24),
                        _buildFieldLabel(context.tr('available_time_slots_req', fallback: 'Available Time Slots *')),
                        const SizedBox(height: 8),
                        _buildConsultationHoursBanner(),
                        const SizedBox(height: 12),
                        () {
                          final filteredSlots = _getFilteredTimeSlots();
                          if (filteredSlots.isEmpty) {
                            final hasHours = (_selectedDoctor?.slotStartTime != null && _selectedDoctor!.slotStartTime!.trim().isNotEmpty) ||
                                             (_selectedDoctor?.morningStartTime != null && _selectedDoctor!.morningStartTime!.trim().isNotEmpty);
                            String message = context.tr('no_slots_today', fallback: 'No more slots available for this date');
                            if (!hasHours) {
                              message = 'Doctor has not configured consultation hours.';
                            }
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 20),
                              child: Center(
                                child: Text(
                                  message,
                                  style: const TextStyle(
                                    color: Colors.red,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            );
                          }
                          return GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  childAspectRatio: 2.5,
                                  crossAxisSpacing: 8,
                                  mainAxisSpacing: 8,
                                ),
                            itemCount: filteredSlots.length,
                            itemBuilder: (context, index) {
                              final time = filteredSlots[index];
                              final isSelected = _selectedTime == time;
                              return MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: InkWell(
                                  onTap: () =>
                                      setState(() => _selectedTime = time),
                                  borderRadius: BorderRadius.circular(8),
                                  hoverColor: AppTheme.primaryColor.withOpacity(
                                    0.05,
                                  ),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? AppTheme.primaryColor
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: isSelected
                                            ? AppTheme.primaryColor
                                            : AppTheme.borderColor,
                                        width: isSelected ? 1.5 : 1,
                                      ),
                                      boxShadow: isSelected
                                          ? [
                                              BoxShadow(
                                                color: AppTheme.primaryColor
                                                    .withOpacity(0.3),
                                                blurRadius: 8,
                                                offset: const Offset(0, 4),
                                              ),
                                            ]
                                          : [],
                                    ),
                                    child: Center(
                                      child: Text(
                                        time,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: isSelected
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                          color: isSelected
                                              ? Colors.white
                                              : const Color(0xFF1E293B),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          );
                        }(),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                // Summary section at bottom for mobile
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9).withOpacity(0.5),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppTheme.borderColor.withOpacity(0.5),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('appointment_summary', fallback: 'Appointment Summary'),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 24),

                      if (_selectedPatient != null)
                        _buildSummaryItem(
                          Icons.person_outline,
                          context.tr('patient_name_label', fallback: 'Patient'),
                          _selectedPatient!.name,
                        ),

                      if (_selectedDoctor != null)
                        _buildSummaryItem(
                          Icons.medical_services_outlined,
                          context.tr('doctor_label', fallback: 'Doctor'),
                          _selectedDoctor!.fullname,
                          subtitle: _selectedDept != null ? _getTranslatedDepartment(_selectedDept!) : null,
                        ),

                      if (_bookingDate != null)
                        _buildSummaryItem(
                          Icons.calendar_month_outlined,
                          context.tr('date_heading', fallback: 'Date'),
                          DateFormat('dd/MM/yyyy').format(_bookingDate!),
                        ),

                      if (_selectedTime != null)
                        _buildSummaryItem(
                          Icons.access_time,
                          context.tr('time_heading', fallback: 'Time'),
                          _selectedTime!,
                        ),

                      if (_selectedApptType != null && _selectedApptType!.isNotEmpty)
                        _buildSummaryItem(
                          Icons.info_outline,
                          context.tr('type_heading', fallback: 'Type'),
                          _getTranslatedApptType(_selectedApptType),
                        ),

                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed:
                            (_selectedPatient != null &&
                                _selectedDoctor != null &&
                                _bookingDate != null &&
                                _selectedTime != null &&
                                _selectedApptType != null &&
                                _selectedApptType!.isNotEmpty)
                            ? () async {
                                try {
                                  _validateVitals();
                                  if (_selectedApptType == null || _selectedApptType!.trim().isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          context.tr('appointment_type_required', fallback: 'Appointment Type is required'),
                                        ),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                    return;
                                  }
                                  final hasVitalsDuringBooking =
                                      _bpSystolicController.text.trim().isNotEmpty &&
                                      _tempController.text.trim().isNotEmpty;
                                  final appointment = AppointmentModel(
                                    doctorId: _selectedDoctor?.id,
                                    patientId: _selectedPatient!.id!,
                                    patientName: _selectedPatient!.name,
                                    department: _selectedDept!,
                                    doctorName: _selectedDoctor!.fullname,
                                    appointmentDate: DateFormat(
                                      'dd/MM/yyyy',
                                    ).format(_bookingDate!),
                                    appointmentTime: _selectedTime!,
                                    appointmentType: _selectedApptType!,
                                    bloodPressureSystolic: int.tryParse(
                                      _bpSystolicController.text,
                                    ),
                                    bloodPressureDiastolic: int.tryParse(
                                      _bpDiastolicController.text,
                                    ),
                                    sugarLevel: double.tryParse(
                                      _sugarController.text,
                                    ),
                                    temperature: double.tryParse(
                                      _tempController.text,
                                    ),
                                    reasonForVisit: _reasonController.text,
                                    status: hasVitalsDuringBooking ? 'Waiting' : 'Confirmed',
                                  );

                                  await _appointmentController.bookAppointment(
                                    appointment,
                                  );

                                  final path = GoRouterState.of(context).matchedLocation;
                                  if (path.startsWith('/nurse')) {
                                    context.go(AppRoutes.nurseAppointments);
                                  } else if (path.startsWith('/reception')) {
                                    context.go(AppRoutes.frontDeskAppointments);
                                  } else {
                                    setState(() => _isBookingAppointment = false);
                                  }

                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        context.tr('appointment_booked_success', fallback: 'Appointment Booked Successfully!'),
                                      ),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                  _clearSelections();
                                  _fetchData(); // Refresh the table
                                } catch (e) {
                                  final cleanMsg = e.toString()
                                      .replaceAll('Exception: ', '')
                                      .replaceAll('Error: ', '')
                                      .trim();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(cleanMsg.isNotEmpty ? cleanMsg : 'Unable to book appointment. Please try again.'),
                                      backgroundColor: AppTheme.dangerColor,
                                    ),
                                  );
                                }
                              }
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 40,
                            vertical: 20,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          minimumSize: const Size(0, 52),
                          elevation: 0,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              context.tr('book_appointment', fallback: 'Book Appointment'),
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    // Desktop View
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          const SizedBox(height: 32),
          if (_isLoadingData)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: CircularProgressIndicator(color: AppTheme.primaryColor),
              ),
            ),
          if (_errorMessage != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left Column: Scrollable Form
                Expanded(
                  flex: 2,
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 32),
                      child: Column(
                        children: [
                          _buildFormCard(
                            title: '',
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildFieldLabel(context.tr('select_patient_req', fallback: 'Select Patient *')),
                                _buildDropdown<PatientModel>(
                                  hint: '',
                                  value: _selectedPatient,
                                  items: _patients,
                                  itemLabel: (p) => '${p.name} (${p.patientId ?? "N/A"})',
                                  onChanged: (val) =>
                                      setState(() => _selectedPatient = val),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          _buildFormCard(
                            title: context.tr('patient_vitals_label', fallback: 'Patient Vitals'),
                            headerExtra: TextButton(
                              onPressed: () {},
                              child: Text(
                                context.tr('collect_vitals', fallback: 'Collect vitals during booking'),
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 4,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _buildFieldLabel(context.tr('blood_pressure', fallback: 'Blood Pressure')),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: _buildTextField(
                                              controller: _bpSystolicController,
                                              hint: '120',
                                              maxLength: 3,
                                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                              validator: (val) {
                                                final text = val?.trim() ?? '';
                                                if (text.isEmpty) return null;
                                                final num = int.tryParse(text);
                                                if (num == null) return 'Enter a number';
                                                if (num == 0) return 'Cannot be 0';
                                                if (num < 90 || num > 300) return 'Must be 90 to 300';
                                                return null;
                                              },
                                            ),
                                          ),
                                          const Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: 8.0,
                                            ),
                                            child: Text(
                                              '/',
                                              style: TextStyle(
                                                fontSize: 18,
                                                color: Color(0xFF94A3B8),
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            child: _buildTextField(
                                              controller: _bpDiastolicController,
                                              hint: '80',
                                              maxLength: 3,
                                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                              validator: (val) {
                                                final text = val?.trim() ?? '';
                                                if (text.isEmpty) return null;
                                                final num = int.tryParse(text);
                                                if (num == null) return 'Enter a number';
                                                if (num == 0) return 'Cannot be 0';
                                                if (num < 50 || num > 180) return 'Must be 50 to 180';
                                                return null;
                                              },
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  flex: 3,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _buildFieldLabel(context.tr('sugar_level_plain', fallback: 'Sugar Level')),
                                      _buildTextField(
                                        controller: _sugarController,
                                        hint: '100 mg/dL',
                                        maxLength: 6,
                                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                                        validator: (val) {
                                          final text = val?.trim() ?? '';
                                          if (text.isEmpty) return null;
                                          final num = double.tryParse(text);
                                          if (num == null) return 'Enter a number';
                                          if (num == 0) return 'Cannot be 0';
                                          if (num < 30 || num > 600) return 'Must be 30 to 600';
                                          return null;
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  flex: 3,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _buildFieldLabel(context.tr('temperature', fallback: 'Temperature')),
                                      _buildTextField(
                                        controller: _tempController,
                                        hint: '98.6°F',
                                        maxLength: 5,
                                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                                        validator: (val) {
                                          final text = val?.trim() ?? '';
                                          if (text.isEmpty) return null;
                                          final num = double.tryParse(text);
                                          if (num == null) return 'Enter a number';
                                          if (num == 0) return 'Cannot be 0';
                                          if (num < 90 || num > 115) return 'Must be 90 to 115';
                                          return null;
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _buildFormCard(
                            title: context.tr('visit_details', fallback: 'Visit Details'),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildFieldLabel(context.tr('appointment_type_req', fallback: 'Appointment Type *')),
                                _buildDropdown<String>(
                                  hint: context.tr('select_appointment_type', fallback: 'Select Appointment Type'),
                                  value: _selectedApptType,
                                  items: _apptTypes,
                                  itemLabel: (s) => _getTranslatedApptType(s),
                                  validator: (val) {
                                    if (val == null || val.trim().isEmpty || _selectedApptType == null || _selectedApptType!.trim().isEmpty) {
                                      return context.tr('appointment_type_required', fallback: 'Appointment Type is required');
                                    }
                                    return null;
                                  },
                                  onChanged: (val) =>
                                      setState(() => _selectedApptType = val),
                                ),
                                const SizedBox(height: 16),
                                _buildFieldLabel(context.tr('reason_req', fallback: 'Reason *')),
                                _buildTextField(
                                  controller: _reasonController,
                                  hint: context.tr('reason_hint', fallback: 'e.g. Regular check-up, fever, etc.'),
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
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          _buildFormCard(
                            title: context.tr('department_doctor', fallback: 'Department & Doctor'),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildFieldLabel(context.tr('department_req', fallback: 'Department *')),
                                _buildDropdown<String>(
                                  hint: '',
                                  value: _selectedDept,
                                  items: _departments,
                                  itemLabel: (s) => _getTranslatedDepartment(s),
                                  onChanged: (val) {
                                    if (val != _selectedDept) {
                                      setState(() {
                                        _selectedDept = val;
                                        _selectedDoctor = null;
                                        _selectedTime = null;
                                      });
                                      _updateAvailableSlots();
                                    }
                                  },
                                ),
                                if (_selectedDept != null) ...[
                                  const SizedBox(height: 24),
                                  _buildFieldLabel(context.tr('select_doctor_req', fallback: 'Select Doctor *')),
                                  const SizedBox(height: 4),
                                  SizedBox(
                                    height: 76,
                                    child:
                                        _doctors
                                            .where(
                                              (d) =>
                                                  d.specialization ==
                                                  _selectedDept,
                                            )
                                            .isEmpty
                                        ? Center(
                                            child: Text(
                                              context.tr('no_doctors_available', fallback: 'No doctors available in this department'),
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey,
                                              ),
                                            ),
                                          )
                                        : ListView.separated(
                                            scrollDirection: Axis.horizontal,
                                            itemCount: _doctors
                                                .where(
                                                  (d) =>
                                                      d.specialization ==
                                                      _selectedDept,
                                                )
                                                .length,
                                            separatorBuilder: (_, __) =>
                                                const SizedBox(width: 16),
                                            itemBuilder: (context, index) {
                                              final doc = _doctors
                                                  .where(
                                                    (d) =>
                                                        d.specialization ==
                                                        _selectedDept,
                                                  )
                                                  .toList()[index];
                                              final isSelected = (_selectedDoctor?.id != null && _selectedDoctor?.id == doc.id) ||
                                                  (_selectedDoctor?.fullname.trim().toLowerCase() ==
                                                      doc.fullname.trim().toLowerCase());
                                              return InkWell(
                                                onTap: () {
                                                  setState(() {
                                                    _selectedDoctor = doc;
                                                    _selectedTime = null;
                                                  });
                                                  _updateAvailableSlots();
                                                },
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 16,
                                                        vertical: 8,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: isSelected
                                                        ? const Color(
                                                            0xFFF0F7FF,
                                                          )
                                                        : Colors.white,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          12,
                                                        ),
                                                    border: Border.all(
                                                      color: isSelected
                                                          ? const Color(
                                                            0xFF3B82F6,
                                                            )
                                                          : AppTheme
                                                                .borderColor,
                                                    ),
                                                  ),
                                                  child: Row(
                                                    children: [
                                                      Icon(
                                                        isSelected
                                                            ? Icons
                                                                  .radio_button_checked
                                                            : Icons
                                                                  .radio_button_off,
                                                        size: 18,
                                                        color: isSelected
                                                            ? const Color(
                                                                0xFF3B82F6,
                                                              )
                                                            : const Color(
                                                                0xFF94A3B8,
                                                              ),
                                                      ),
                                                      const SizedBox(width: 12),
                                                      CircleAvatar(
                                                        radius: 14,
                                                        backgroundColor:
                                                            const Color(
                                                              0xFF1E40AF,
                                                            ),
                                                        child: Text(
                                                          _getInitials(
                                                            doc.fullname,
                                                          ),
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 10,
                                                                color: Colors
                                                                    .white,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                              ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 12),
                                                      Column(
                                                        mainAxisAlignment:
                                                            MainAxisAlignment
                                                                .center,
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(
                                                            doc.fullname,
                                                            style:
                                                                const TextStyle(
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .bold,
                                                                  fontSize: 13,
                                                                  color: Color(
                                                                    0xFF2D3748,
                                                                  ),
                                                                ),
                                                          ),
                                                          if (doc.staffUniqueId != null && doc.staffUniqueId!.isNotEmpty) ...[
                                                            const SizedBox(height: 2),
                                                            Text(
                                                              doc.staffUniqueId!,
                                                              style: const TextStyle(
                                                                color: AppTheme.textSecondaryColor,
                                                                fontSize: 10,
                                                              ),
                                                            ),
                                                          ],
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
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),
                          _buildFormCard(
                            title: context.tr('date_and_time', fallback: 'Date & Time'),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildFieldLabel(context.tr('appointment_date_req', fallback: 'Appointment Date *')),
                                TextField(
                                  controller: _dateController,
                                  readOnly: true,
                                  onTap: () async {
                                    bool hasAnyAvailable = _selectedDoctor?.availableDays?.isNotEmpty ?? false;
                                    DateTime initial = _bookingDate ?? DateTime.now();
                                    
                                    if (hasAnyAvailable) {
                                      for (int i = 0; i < 365; i++) {
                                        if (_isDateSelectable(initial)) break;
                                        initial = initial.add(const Duration(days: 1));
                                      }
                                    }

                                    DateTime? picked = await showDatePicker(
                                      context: context,
                                      initialDate: initial,
                                      firstDate: DateTime.now(),
                                      lastDate: DateTime.now().add(
                                        const Duration(days: 365),
                                      ),
                                      selectableDayPredicate: hasAnyAvailable ? _isDateSelectable : null,
                                    );
                                    if (picked != null) {
                                      setState(() {
                                        _bookingDate = picked;
                                        _dateController.text = DateFormat(
                                          'dd/MM/yyyy',
                                        ).format(picked);
                                        _selectedTime = null; // Reset time
                                      });
                                      _updateAvailableSlots();
                                    }
                                  },
                                  decoration: InputDecoration(
                                    hintText: 'dd/mm/yyyy',
                                    filled: true,
                                    fillColor: Colors.white,
                                    prefixIcon: const Icon(
                                      Icons.calendar_today_outlined,
                                      size: 18,
                                      color: Color(0xFF94A3B8),
                                    ),
                                    suffixIcon: const Icon(
                                      Icons.calendar_month,
                                      size: 18,
                                      color: Color(0xFF1E293B),
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: const BorderSide(
                                        color: AppTheme.borderColor,
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: const BorderSide(
                                        color: AppTheme.primaryColor,
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF1E293B),
                                  ),
                                ),
                                if (_bookingDate != null) ...[
                                  const SizedBox(height: 24),
                                  _buildFieldLabel(context.tr('available_time_slots_req', fallback: 'Available Time Slots *')),
                                  const SizedBox(height: 8),
                                  _buildConsultationHoursBanner(),
                                  const SizedBox(height: 12),
                                  () {
                                    final filteredSlots =
                                        _getFilteredTimeSlots();
                                    if (_selectedDoctor == null) {
                                      return Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 20,
                                        ),
                                        child: Center(
                                          child: Text(
                                            context.tr('select_doctor_req', fallback: 'Please select a doctor to see available time slots'),
                                            style: const TextStyle(
                                              color: Colors.red,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      );
                                    }
                                    if (filteredSlots.isEmpty) {
                                      final hasHours = (_selectedDoctor?.slotStartTime != null && _selectedDoctor!.slotStartTime!.trim().isNotEmpty) ||
                                                       (_selectedDoctor?.morningStartTime != null && _selectedDoctor!.morningStartTime!.trim().isNotEmpty);
                                      String message = context.tr('no_slots_today', fallback: 'No more slots available for this date');
                                      if (!hasHours) {
                                        message = 'Doctor has not configured consultation hours.';
                                      }
                                      return Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 20,
                                        ),
                                        child: Center(
                                          child: Text(
                                            message,
                                            style: const TextStyle(
                                              color: Colors.red,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      );
                                    }
                                    return GridView.builder(
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      gridDelegate:
                                          const SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: 4,
                                            childAspectRatio: 2.5,
                                            crossAxisSpacing: 12,
                                            mainAxisSpacing: 12,
                                          ),
                                      itemCount: filteredSlots.length,
                                      itemBuilder: (context, index) {
                                        final time = filteredSlots[index];
                                        final isSelected =
                                            _selectedTime == time;
                                        return InkWell(
                                          onTap: () => setState(
                                            () => _selectedTime = time,
                                          ),
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: isSelected
                                                  ? AppTheme.primaryColor
                                                  : Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color: isSelected
                                                    ? AppTheme.primaryColor
                                                    : AppTheme.borderColor,
                                              ),
                                            ),
                                            child: Center(
                                              child: Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Icon(
                                                    Icons.access_time,
                                                    size: 14,
                                                    color: isSelected
                                                        ? Colors.white
                                                        : const Color(
                                                            0xFF94A3B8,
                                                          ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    time,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight: isSelected
                                                          ? FontWeight.bold
                                                          : FontWeight.normal,
                                                      color: isSelected
                                                          ? Colors.white
                                                          : const Color(
                                                              0xFF1E293B,
                                                            ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    );
                                  }(),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 32),
                // Right Column: Summary
                Expanded(
                  flex: 1,
                  child: SingleChildScrollView(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9).withOpacity(0.5),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppTheme.borderColor.withOpacity(0.5),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr('appointment_summary', fallback: 'Appointment Summary'),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: AppTheme.textPrimaryColor,
                              ),
                            ),
                            const SizedBox(height: 4),

                            if (_selectedPatient != null)
                              _buildSummaryItem(
                                Icons.person_outline,
                                context.tr('patient_name_label', fallback: 'Patient'),
                                _selectedPatient!.name,
                              ),

                            if (_selectedDoctor != null)
                              _buildSummaryItem(
                                Icons.medical_services_outlined,
                                context.tr('doctor_label', fallback: 'Doctor'),
                                _selectedDoctor!.fullname,
                                subtitle: _selectedDept != null ? _getTranslatedDepartment(_selectedDept!) : null,
                              ),

                            if (_bookingDate != null)
                              _buildSummaryItem(
                                Icons.calendar_month_outlined,
                                context.tr('date_heading', fallback: 'Date'),
                                DateFormat(
                                  'dd/MM/yyyy',
                                ).format(_bookingDate!),
                              ),

                            if (_selectedTime != null)
                              _buildSummaryItem(
                                Icons.access_time,
                                context.tr('time_heading', fallback: 'Time'),
                                _selectedTime!,
                              ),

                            if (_selectedApptType != null && _selectedApptType!.isNotEmpty)
                              _buildSummaryItem(
                                Icons.info_outline,
                                context.tr('type_heading', fallback: 'Type'),
                                _getTranslatedApptType(_selectedApptType),
                              ),

                            const SizedBox(height: 8),
                            ElevatedButton(
                              onPressed:
                                  (_selectedPatient != null &&
                                      _selectedDoctor != null &&
                                      _bookingDate != null &&
                                      _selectedTime != null &&
                                      _selectedApptType != null &&
                                      _selectedApptType!.isNotEmpty)
                                  ? () async {
                                      try {
                                        _validateVitals();
                                        if (_selectedApptType == null || _selectedApptType!.trim().isEmpty) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                context.tr('appointment_type_required', fallback: 'Appointment Type is required'),
                                              ),
                                              backgroundColor: Colors.red,
                                            ),
                                          );
                                          return;
                                        }
                                        final hasVitalsDuringBooking =
                                            _bpSystolicController.text.trim().isNotEmpty &&
                                            _tempController.text.trim().isNotEmpty;
                                        final appointment = AppointmentModel(
                                          doctorId: _selectedDoctor?.id,
                                          patientId: _selectedPatient!.id!,
                                          patientName: _selectedPatient!.name,
                                          department: _selectedDept!,
                                          doctorName: _selectedDoctor!.fullname,
                                          appointmentDate: DateFormat(
                                            'dd/MM/yyyy',
                                          ).format(_bookingDate!),
                                          appointmentTime: _selectedTime!,
                                          appointmentType: _selectedApptType!,
                                          bloodPressureSystolic: int.tryParse(
                                            _bpSystolicController.text,
                                          ),
                                          bloodPressureDiastolic: int.tryParse(
                                            _bpDiastolicController.text,
                                          ),
                                          sugarLevel: double.tryParse(
                                            _sugarController.text,
                                          ),
                                          temperature: double.tryParse(
                                            _tempController.text,
                                          ),
                                          reasonForVisit:
                                              _reasonController.text,
                                          status: hasVitalsDuringBooking ? 'Waiting' : 'Confirmed',
                                        );

                                        await _appointmentController
                                            .bookAppointment(appointment);
                                         final path = GoRouterState.of(context).matchedLocation;
                                         if (path.startsWith('/nurse')) {
                                           context.go(AppRoutes.nurseAppointments);
                                         } else if (path.startsWith('/reception')) {
                                           context.go(AppRoutes.frontDeskAppointments);
                                         } else {
                                           setState(
                                             () => _isBookingAppointment = false,
                                           );
                                         }

                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              context.tr('appointment_booked_success', fallback: 'Appointment Booked Successfully!'),
                                            ),
                                            backgroundColor: Colors.green,
                                          ),
                                        );
                                        _clearSelections();
                                        _fetchData(); // Refresh the table
                                      } catch (e) {
                                          final cleanMsg = e.toString()
                                              .replaceAll('Exception: ', '')
                                              .replaceAll('Error: ', '')
                                              .trim();
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(cleanMsg.isNotEmpty ? cleanMsg : 'Unable to book appointment. Please try again.'),
                                              backgroundColor: AppTheme.dangerColor,
                                            ),
                                          );
                                        }
                                    }
                                  : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primaryColor,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                minimumSize: const Size(0, 44),
                                elevation: 0,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    context.tr('book_appointment', fallback: 'Book Appointment'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFieldLabel(String label) {
    if (!label.contains('*')) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8.0),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.black,
          ),
        ),
      );
    }

    final parts = label.split('*');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: parts[0],
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.black,
                fontFamily: AppTheme.fontFamily,
              ),
            ),
            const TextSpan(
              text: '*',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.red,
                fontFamily: AppTheme.fontFamily,
              ),
            ),
            if (parts.length > 1 && parts[1].isNotEmpty)
              TextSpan(
                text: parts[1],
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF4A5568),
                  fontFamily: AppTheme.fontFamily,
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
  }) {
    return TextFormField(
      controller: controller,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: validator,
      decoration: InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        isDense: true,
        counterText: maxLength != null ? '' : null,
        errorMaxLines: 2,
        errorStyle: const TextStyle(
          fontSize: 11,
          color: AppTheme.dangerColor,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppTheme.borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(
            color: AppTheme.primaryColor,
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(
            color: AppTheme.dangerColor,
            width: 1,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(
            color: AppTheme.dangerColor,
            width: 1.5,
          ),
        ),
      ),
      style: const TextStyle(fontSize: 14, color: Color(0xFF1E293B)),
      maxLength: maxLength,
      keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
      inputFormatters: inputFormatters ??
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

  Widget _buildSummaryItem(
    IconData icon,
    String label,
    String value, {
    String? subtitle,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor.withOpacity(0.5)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: const Color(0xFF3B82F6)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xFF64748B),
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

  void _validateVitals() {
    final reasonText = _reasonController.text.trim();
    if (reasonText.isEmpty) {
      throw 'Reason for visit is required';
    }
    if (!RegExp(r'[a-zA-Z]').hasMatch(reasonText)) {
      throw 'Reason for visit must contain at least one alphabet character';
    }
    if (reasonText.length > 500) {
      throw 'Reason for visit must not exceed 500 characters';
    }

    final sysText = _bpSystolicController.text.trim();
    final diaText = _bpDiastolicController.text.trim();
    final sugarText = _sugarController.text.trim();
    final tempText = _tempController.text.trim();

    if (sysText.isNotEmpty) {
      final val = int.tryParse(sysText);
      if (val == null) throw 'BP Systolic must be an integer';
      if (val == 0) throw 'BP Systolic cannot be 0';
      if (val < 90 || val > 300) throw 'BP Systolic must be between 90 and 300 mmHg';
    }
    if (diaText.isNotEmpty) {
      final val = int.tryParse(diaText);
      if (val == null) throw 'BP Diastolic must be an integer';
      if (val == 0) throw 'BP Diastolic cannot be 0';
      if (val < 50 || val > 180) throw 'BP Diastolic must be between 50 and 180 mmHg';
    }
    if (sugarText.isNotEmpty) {
      final val = double.tryParse(sugarText);
      if (val == null) throw 'Sugar Level must be a number';
      if (val == 0) throw 'Sugar Level cannot be 0';
      if (val < 30 || val > 600) throw 'Sugar Level must be between 30 and 600 mg/dL';
    }
    if (tempText.isNotEmpty) {
      final val = double.tryParse(tempText);
      if (val == null) throw 'Temperature must be a number';
      if (val == 0) throw 'Temperature cannot be 0';
      if (val < 90 || val > 115) throw 'Temperature must be between 90 and 115 °F';
    }
  }

  void _clearSelections() {
    _selectedPatient = null;
    _selectedDept = null;
    _selectedDoctor = null;
    _selectedTime = null;
    _bookingDate = null;
    _dateController.text = '';
    _bpSystolicController.clear();
    _bpDiastolicController.clear();
    _sugarController.clear();
    _tempController.clear();
    _reasonController.clear();
    _selectedApptType = null;
  }

  Widget _buildFormCard({
    required String title,
    required Widget child,
    Widget? headerExtra,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor.withOpacity(0.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.01),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title.isNotEmpty || headerExtra != null) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (title.isNotEmpty)
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                if (headerExtra != null) headerExtra,
              ],
            ),
            const SizedBox(height: 20),
          ],
          child,
        ],
      ),
    );
  }

  Widget _buildDropdown<T>({
    required String hint,
    T? value,
    required List<T> items,
    required String Function(T) itemLabel,
    required Function(T?) onChanged,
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
      hint: hint.isNotEmpty ? hint : 'Select...',
      value: selectedIndexString,
      dropdownMap: map,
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

  Widget _buildViewSwitcher({bool isMobile = false}) {
    final modes = [
      {
        'key': 'Table',
        'label': context.tr('table_view', fallback: 'Table View'),
        'icon': Icons.table_rows_outlined,
      },
      {
        'key': 'Hospital',
        'label': context.tr('hospital_view', fallback: 'Hospital View'),
        'icon': Icons.local_hospital_outlined,
      },
      {
        'key': 'Doctor',
        'label': context.tr('doctor_view', fallback: 'Doctor View'),
        'icon': Icons.medical_services_outlined,
      },
      {
        'key': 'Both',
        'label': context.tr('hospital_doctor_view', fallback: 'Hospital & Doctor View'),
        'icon': Icons.view_column_outlined,
      },
    ];

    Widget buildModePill(Map<String, Object> m, {bool expand = false}) {
      final key = m['key'] as String;
      final label = m['label'] as String;
      final icon = m['icon'] as IconData;
      final isSel = _currentViewMode == key;

      final pill = InkWell(
        onTap: () => setState(() => _currentViewMode = key),
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 10 : 12,
            vertical: 7,
          ),
          decoration: BoxDecoration(
            color: isSel ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: isSel
                ? [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : const [],
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: isSel
                    ? AppTheme.primaryColor
                    : AppTheme.textSecondaryColor,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSel ? FontWeight.w700 : FontWeight.w600,
                    color: isSel
                        ? AppTheme.primaryColor
                        : AppTheme.textSecondaryColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      );

      return expand ? Expanded(child: pill) : pill;
    }

    if (isMobile) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.borderColor.withOpacity(0.6)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                buildModePill(modes[0], expand: true),
                const SizedBox(width: 4),
                buildModePill(modes[1], expand: true),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                buildModePill(modes[2], expand: true),
                const SizedBox(width: 4),
                buildModePill(modes[3], expand: true),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.borderColor.withOpacity(0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < modes.length; i++) ...[
            buildModePill(modes[i]),
            if (i < modes.length - 1) const SizedBox(width: 4),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader(bool isMobile) {
    final Widget refreshButton = OutlinedButton.icon(
      onPressed: _isLoadingData ? null : _fetchData,
      icon: _isLoadingData
          ? const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.refresh, size: 15),
      label: Text(
        context.tr('refresh', fallback: 'Refresh'),
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontSize: isMobile ? 12 : 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppTheme.primaryColor,
        side: const BorderSide(color: AppTheme.primaryColor),
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 10 : 12,
          vertical: 6,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        minimumSize: Size(0, isMobile ? 34 : 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );

    final Widget bookButton = ElevatedButton.icon(
      onPressed: () {
        final path = GoRouterState.of(context).matchedLocation;
        if (path.startsWith('/nurse')) {
          context.go(AppRoutes.nurseBookAppointment);
        } else if (path.startsWith('/reception')) {
          context.go(AppRoutes.frontDeskBookAppointment);
        } else {
          setState(() => _isBookingAppointment = true);
        }
      },
      icon: const Icon(Icons.add, size: 16),
      label: Text(
        context.tr('book_appointment', fallback: 'Book Appointment'),
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontSize: isMobile ? 12 : 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 12 : 14,
          vertical: 6,
        ),
        minimumSize: Size(0, isMobile ? 34 : 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        elevation: 0,
      ),
    );

    if (isMobile) {
      return Column(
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
                      context.tr('appointments', fallback: 'Appointments'),
                      style: AppTheme.pageTitleStyle(context, isMobile: true),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.tr('manage_appointments_sub', fallback: 'Manage and schedule patient appointments'),
                      style: AppTheme.pageSubtitleStyle(context, isMobile: true),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              refreshButton,
              bookButton,
            ],
          ),
          const SizedBox(height: 10),
          _buildViewSwitcher(isMobile: true),
        ],
      );
    }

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
                    context.tr('appointments', fallback: 'Appointments'),
                    style: AppTheme.pageTitleStyle(context, isMobile: false),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    context.tr('manage_appointments_sub', fallback: 'Manage and schedule patient appointments'),
                    style: AppTheme.pageSubtitleStyle(context, isMobile: false),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                refreshButton,
                const SizedBox(width: 8),
                bookButton,
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        _buildViewSwitcher(isMobile: false),
      ],
    );
  }

  Widget _buildStatCards(bool isMobile) {
    DateTime displayDate = _filterDate ?? DateTime.now();
    String dateStr1 = DateFormat('dd/MM/yyyy').format(displayDate);
    String dateStr2 = DateFormat('yyyy-MM-dd').format(displayDate);

    // Filter appointments for the selected/today date
    final targetAppts = _appointments.where((a) {
      final s = a.status.trim().toLowerCase();
      if (s == 'admitted' || s == 'admission requested') return false;
      String apptDate = a.appointmentDate;
      if (apptDate.contains('T')) {
        apptDate = apptDate.split('T')[0];
      }
      return apptDate == dateStr1 || apptDate == dateStr2;
    }).toList();

    int total = targetAppts.length;
    int confirmed = targetAppts.where((a) => a.status == 'Confirmed').length;
    int cancelled = targetAppts.where((a) => a.status == 'Cancelled').length;

    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            context.tr('total_today', fallback: 'Total Today'),
            total.toString(),
            icon: Icons.calendar_today_rounded,
            accentColor: const Color(0xFF005691),
            isMobile: isMobile,
          ),
        ),
        SizedBox(width: isMobile ? 8 : 12),
        Expanded(
          child: _buildStatCard(
            context.tr('confirmed', fallback: 'Confirmed'),
            confirmed.toString(),
            icon: Icons.check_circle_rounded,
            accentColor: const Color(0xFF16A34A),
            isMobile: isMobile,
          ),
        ),
        SizedBox(width: isMobile ? 8 : 12),
        Expanded(
          child: _buildStatCard(
            context.tr('cancelled', fallback: 'Cancelled'),
            cancelled.toString(),
            icon: Icons.cancel_rounded,
            accentColor: const Color(0xFFDC2626),
            isMobile: isMobile,
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(
    String label,
    String value, {
    required IconData icon,
    required Color accentColor,
    required bool isMobile,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 10 : 14,
        vertical: isMobile ? 10 : 12,
      ),
      decoration: BoxDecoration(
        color: accentColor.withOpacity(0.04),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accentColor.withOpacity(0.2)),
        boxShadow: [
          BoxShadow(
            color: accentColor.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: const Color(0xFF64748B),
                    fontSize: isMobile ? 11.5 : 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    color: accentColor,
                    fontSize: isMobile ? 18 : 22,
                    fontWeight: FontWeight.bold,
                    height: 1.1,
                    letterSpacing: -0.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: EdgeInsets.all(isMobile ? 6 : 9),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: accentColor.withOpacity(0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Icon(icon, color: accentColor, size: isMobile ? 17 : 20),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters(bool isMobile) {
    final statusOptions = {
      'All Status': context.tr('all_status', fallback: 'All Status'),
      'Confirmed': context.tr('status_confirmed', fallback: 'Confirmed'),
      'Waiting': context.tr('status_waiting', fallback: 'Waiting'),
      'In Consultation': context.tr('status_in_consultation', fallback: 'In Consultation'),
      'Completed': context.tr('status_completed', fallback: 'Completed'),
      'No Show': context.tr('status_no_show', fallback: 'No Show'),
      'Cancelled': context.tr('status_cancelled', fallback: 'Cancelled'),
    };

    final Widget searchBar = Container(
      height: 40,
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.getBorderColor(context)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          Icon(
            Icons.search,
            size: 18,
            color: AppTheme.getTextSecondaryColor(context),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _apptSearchController,
              style: TextStyle(
                color: AppTheme.getTextPrimaryColor(context),
                fontSize: 13,
              ),
              onChanged: (v) => setState(() {
                _searchQuery = v;
                _currentPage = 0;
              }),
              decoration: InputDecoration(
                hintText: context.tr(
                  'search_appointments',
                  fallback: 'Search appointments by patient, doctor, or department...',
                ),
                hintStyle: TextStyle(
                  fontSize: 13,
                  color: AppTheme.getTextSecondaryColor(context),
                ),
                filled: false,
                fillColor: Colors.transparent,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (_searchQuery.isNotEmpty)
            GestureDetector(
              onTap: () {
                _apptSearchController.clear();
                setState(() {
                  _searchQuery = '';
                  _currentPage = 0;
                });
              },
              child: const Padding(
                padding: EdgeInsets.only(left: 6),
                child: Icon(
                  Icons.clear,
                  size: 16,
                  color: AppTheme.textSecondaryColor,
                ),
              ),
            ),
        ],
      ),
    );

    final Widget statusDropdown = CustomDropdownSearch(
      label: '',
      value: _selectedStatus,
      dropdownMap: statusOptions,
      height: 40,
      onChanged: (val) {
        if (val != null) {
          setState(() {
            _selectedStatus = val;
            _currentPage = 0;
          });
        }
      },
    );

    final Widget datePicker = Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppTheme.isDark(context)
            ? AppTheme.darkInputFillColor
            : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.getBorderColor(context)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.calendar_today,
            size: 15,
            color: AppTheme.getTextSecondaryColor(context),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: isMobile ? 1 : 0,
            child: InkWell(
              onTap: () async {
                DateTime? picked = await showDatePicker(
                  context: context,
                  initialDate: _filterDate ?? DateTime.now(),
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2101),
                );
                if (picked != null) {
                  setState(() {
                    _filterDate = picked;
                    _currentPage = 0;
                  });
                }
              },
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _filterDate == null
                      ? 'Select Date'
                      : DateFormat('dd/MM/yyyy').format(_filterDate!),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppTheme.getTextPrimaryColor(context),
                  ),
                ),
              ),
            ),
          ),
          if (_filterDate != null)
            GestureDetector(
              onTap: () => setState(() {
                _filterDate = null;
                _currentPage = 0;
              }),
              child: const Padding(
                padding: EdgeInsets.only(left: 6),
                child: Icon(Icons.close, size: 15),
              ),
            ),
        ],
      ),
    );

    if (isMobile) {
      return Column(
        children: [
          searchBar,
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: statusDropdown),
              const SizedBox(width: 8),
              Expanded(child: datePicker),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: searchBar),
        const SizedBox(width: 10),
        SizedBox(width: 170, child: statusDropdown),
        const SizedBox(width: 10),
        datePicker,
      ],
    );
  }

  Widget _buildAppointmentsTable(bool isMobile) {
    final filteredAppts = _appointments.where((a) {
      final s = a.status.trim().toLowerCase();
      if (s == 'admitted' || s == 'admission requested') {
        return false;
      }
      if (_selectedStatus != 'All Status') {
        final currentNormalized = a.status.toLowerCase().replaceAll('-', ' ').trim();
        final filterNormalized = _selectedStatus.toLowerCase().replaceAll('-', ' ').trim();
        if (currentNormalized != filterNormalized) {
          return false;
        }
      }
      if (_filterDate != null) {
        String apptDate = a.appointmentDate;
        if (apptDate.contains('T')) {
          apptDate = apptDate.split('T')[0];
        }
        String filterFormat1 = DateFormat('yyyy-MM-dd').format(_filterDate!);
        String filterFormat2 = DateFormat('dd/MM/yyyy').format(_filterDate!);
        if (apptDate != filterFormat1 && apptDate != filterFormat2) {
          return false;
        }
      }
      if (_searchQuery.trim().isNotEmpty) {
        final query = _searchQuery.toLowerCase();
        final matchesQuery = a.patientName.toLowerCase().contains(query) ||
            (a.patientDisplayId?.toLowerCase().contains(query) ?? false) ||
            (a.patientPhone?.toLowerCase().contains(query) ?? false) ||
            a.doctorName.toLowerCase().contains(query) ||
            a.department.toLowerCase().contains(query);
        if (!matchesQuery) return false;
      }
      return true;
    }).toList();

    final totalAppointments = filteredAppts.length;
    final totalPages = (totalAppointments / _itemsPerPage).ceil();

    if (_currentPage >= totalPages && totalPages > 0) {
      _currentPage = totalPages - 1;
    }
    if (_currentPage < 0) _currentPage = 0;

    final apps = filteredAppts
        .skip(_currentPage * _itemsPerPage)
        .take(_itemsPerPage)
        .toList();

    if (filteredAppts.isEmpty) {
      bool isToday = false;
      if (_filterDate != null) {
        DateTime now = DateTime.now();
        isToday =
            _filterDate!.year == now.year &&
            _filterDate!.month == now.month &&
            _filterDate!.day == now.day;
      }

      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 60),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.event_busy, size: 64, color: Colors.grey.shade300),
              const SizedBox(height: 16),
              Text(
                isToday ? 'No appointments today' : 'No appointments found',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Try changing the filters or book a new appointment',
                style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
              ),
            ],
          ),
        ),
      );
    }

    if (isMobile) {
      return Column(
        children: [
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: apps.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final appt = apps[index];
              return _buildAppointmentCardMobile(appt);
            },
          ),
          if (totalPages > 1) ...[
            const SizedBox(height: 16),
            _buildPaginationControls(totalPages, true),
          ],
        ],
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.getBorderColor(context)),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            decoration: AppTheme.tableHeaderDecoration(context),
            child: Row(
              children: [
                _buildTableHeader('S.No', icon: Icons.tag, flex: 1),
                _buildTableHeader('Time', icon: Icons.access_time, flex: 2),
                _buildTableHeader('Date', icon: Icons.calendar_today_outlined, flex: 2),
                _buildTableHeader('Patient', icon: Icons.person_outline, flex: 4),
                _buildTableHeader('Department', icon: Icons.business_outlined, flex: 2),
                _buildTableHeader('Doctor', icon: Icons.medical_services_outlined, flex: 3),
                _buildTableHeader('Type', icon: Icons.category_outlined, flex: 2),
                _buildTableHeader('Reason', icon: Icons.info_outline, flex: 2),
                _buildTableHeader('Status', icon: Icons.verified_outlined, flex: 2),
                _buildTableHeader('Actions', icon: Icons.bolt_outlined, flex: 3, leftPadding: 8),
              ],
            ),
          ),
          const Divider(height: 1),
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: apps.length,
            itemBuilder: (context, index) {
              final appt = apps[index];
              final serialNo = (index + 1) + (_currentPage * _itemsPerPage);
              return Column(
                children: [
                  _buildAppointmentRow(appt, serialNo),
                  const Divider(height: 1),
                ],
              );
            },
          ),
          if (totalPages > 1) ...[
            _buildPaginationControls(totalPages, false),
          ],
        ],
      ),
    );
  }

  Widget _buildAppointmentCardMobile(AppointmentModel appt) {
    final statusColor = AppTheme.getStatusTextColor(appt.status);
    final statusBg = AppTheme.getStatusBgColor(appt.status);
    
    final bool hasVitals = appt.bloodPressureSystolic != null && appt.temperature != null;
    final apptDt = DateFormatter.toDateTime(appt.appointmentDate);
    final bool isFuture = apptDt != null &&
        DateTime(apptDt.year, apptDt.month, apptDt.day)
            .isAfter(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day));

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.getCardColor(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.getBorderColor(context)),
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
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppTheme.borderColor),
                      ),
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: AppTheme.getAvatarColors(appt.patientName)['bg'],
                        child: Text(
                          _getInitials(appt.patientName),
                          style: TextStyle(
                            fontSize: 10,
                            color: AppTheme.getAvatarColors(appt.patientName)['text'],
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            TamilTransliterationHelper.translate(context, appt.patientName),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            _formatDate(appt.appointmentDate),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (appt.tokenNumber != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppTheme.primaryColor.withOpacity(0.3)),
                      ),
                      child: Text(
                        'Token #${appt.tokenNumber}',
                        style: const TextStyle(
                          color: AppTheme.primaryColor,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusBg,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _getTranslatedStatus(appt.status),
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.access_time, size: 14, color: Color(0xFF94A3B8)),
              const SizedBox(width: 8),
              Text(
                appt.appointmentTime,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 24),
              const Icon(
                Icons.medical_services_outlined,
                size: 14,
                color: Color(0xFF94A3B8),
              ),
              const SizedBox(width: 8),
              Text.rich(
                TextSpan(
                  text: appt.doctorName,
                  style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
                  children: [
                    if (appt.doctorDisplayId != null &&
                        appt.doctorDisplayId!.isNotEmpty &&
                        !appt.doctorDisplayId!.startsWith('SPMC-AN'))
                      TextSpan(
                        text: ' (${appt.doctorDisplayId})',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                          fontWeight: FontWeight.normal,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                Icons.business_outlined,
                size: 14,
                color: Color(0xFF94A3B8),
              ),
              const SizedBox(width: 8),
              Text(
                _getTranslatedDepartment(appt.department),
                style: const TextStyle(fontSize: 13, color: Color(0xFF3B82F6)),
              ),
              const Spacer(),
              Text(
                _getTranslatedApptType(appt.appointmentType),
                style: TextStyle(
                  fontSize: 10,
                  color: appt.appointmentType == 'Emergency'
                      ? Colors.red
                      : const Color(0xFF64748B),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (appt.isRescheduled)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF3E8FF),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                context.tr('rescheduled', fallback: 'Rescheduled'),
                style: const TextStyle(
                  color: Color(0xFF9333EA),
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _openViewDetailsDialog(context, appt),
                      icon: const Icon(Icons.visibility, size: 12),
                      label: Text(context.tr('view_details', fallback: 'View Details'), style: const TextStyle(fontSize: 11)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primaryColor,
                        side: BorderSide(color: AppTheme.primaryColor.withOpacity(0.5)),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        minimumSize: const Size(0, 36),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      ),
                    ),
                    if (appt.status == 'Pending Nurse Review' ||
                        appt.status == 'Awaiting Patient Selection')
                      OutlinedButton.icon(
                        onPressed: () => _rejectPendingRequest(appt),
                        icon: const Icon(Icons.cancel_outlined, size: 12, color: Colors.red),
                        label: const Text('Cancel', style: TextStyle(fontSize: 11, color: Colors.red)),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          minimumSize: const Size(0, 36),
                        ),
                      ),
                    if (appt.status == 'Confirmed' || appt.status == 'Scheduled')
                      ElevatedButton.icon(
                        onPressed: () => _checkInAppointment(appt),
                        icon: const Icon(Icons.how_to_reg, size: 12, color: Colors.white),
                        label: Text(context.tr('check_in', fallback: 'Check In'), style: const TextStyle(fontSize: 11)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F766E),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          minimumSize: const Size(0, 36),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                        ),
                      ),
                    if (Provider.of<AuthProvider>(context, listen: false).user?.role.toLowerCase() != 'nurse' &&
                        (appt.status == 'Waiting' ||
                         appt.status == 'Confirmed' ||
                         appt.status == 'Scheduled' ||
                         appt.status == 'Booked' ||
                         appt.status == 'Checked In' ||
                         appt.status == 'Checked-in' ||
                         appt.status == 'Arrived'))
                      ElevatedButton.icon(
                        onPressed: () => _startConsultation(appt),
                        icon: const Icon(Icons.play_arrow_rounded, size: 14, color: Colors.white),
                        label: const Text('Start Consult', style: TextStyle(fontSize: 11)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.secondaryColor,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          minimumSize: const Size(0, 36),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                        ),
                      ),
                    if (Provider.of<AuthProvider>(context, listen: false).user?.role.toLowerCase() != 'nurse' &&
                        appt.status != 'Cancelled')
                      ElevatedButton.icon(
                        onPressed: () {
                          BillingReceiptDialog.show(
                            context,
                            appointmentId: appt.id,
                            onPaymentSuccess: _fetchData,
                          );
                        },
                        icon: Icon(
                          (appt.billingPaymentStatus == 'Paid' || appt.consultationFee == 0)
                              ? Icons.receipt_long
                              : Icons.payment,
                          size: 13,
                          color: Colors.white,
                        ),
                        label: Text(
                          (appt.billingPaymentStatus == 'Paid' || appt.consultationFee == 0)
                              ? 'Receipt'
                              : 'Collect Fee',
                          style: const TextStyle(fontSize: 11),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: (appt.billingPaymentStatus == 'Paid' || appt.consultationFee == 0)
                              ? const Color(0xFF16A34A)
                              : const Color(0xFFD97706),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          minimumSize: const Size(0, 36),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                        ),
                      ),
                    if (appt.status == 'Checked In' || appt.status == 'Checked-in')
                      ElevatedButton.icon(
                        onPressed: () => _checkInAppointment(appt),
                        icon: const Icon(Icons.monitor_heart, size: 12, color: Colors.white),
                        label: const Text('Capture Vitals', style: TextStyle(fontSize: 11)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F766E),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          minimumSize: const Size(0, 36),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                        ),
                      ),
                    if (appt.status == 'Confirmed' ||
                        appt.status == 'Scheduled' ||
                        appt.status == 'Checked In' ||
                        appt.status == 'Checked-in') ...[
                      if (!hasVitals && !isFuture && appt.status != 'Checked In' && appt.status != 'Checked-in')
                        ElevatedButton.icon(
                          onPressed: () => _openVitalsEntryDialog(context, appt),
                          icon: const Icon(Icons.monitor_heart, size: 12, color: Colors.white),
                          label: Text(context.tr('add_vitals', fallback: 'Add Vitals'), style: const TextStyle(fontSize: 11)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0F766E),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            minimumSize: const Size(0, 36),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                          ),
                        ),

                      ElevatedButton(
                        onPressed: () async {
                          String? cancelReason;
                          await showDialog(
                            context: context,
                            barrierDismissible: false,
                            builder: (dialogCtx) {
                              final ctrl = TextEditingController();
                              final formKey = GlobalKey<FormState>();
                              return PopScope(
                                canPop: false,
                                onPopInvokedWithResult: (didPop, result) {
                                  if (didPop) return;
                                  DiscardDialogHelper.handleCancelOrDismiss(dialogCtx, isDirty: ctrl.text.trim().isNotEmpty);
                                },
                                child: AlertDialog(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                title: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: AppTheme.dangerColor.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Icon(
                                        Icons.cancel_outlined,
                                        color: AppTheme.dangerColor,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    const Text(
                                      'Cancel Appointment',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                      ),
                                    ),
                                  ],
                                ),
                                content: SizedBox(
                                  width: 400,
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
                                            color: AppTheme.textSecondaryColor,
                                            fontSize: 14,
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        const Text(
                                          'Reason for Cancellation *',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13,
                                            color: AppTheme.textPrimaryColor,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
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
                                          validator: (val) {
                                            final v = val?.trim() ?? '';
                                            if (v.isEmpty) {
                                              return 'Please enter a cancellation reason';
                                            }
                                            if (v.length < 3) {
                                              return 'Reason must be at least 3 characters';
                                            }
                                            if (v.length > 200) {
                                              return 'Reason cannot exceed 200 characters';
                                            }
                                            if (!RegExp(r'[a-zA-Z]').hasMatch(v)) {
                                              return 'Reason must contain alphabetic characters';
                                            }
                                            return null;
                                          },
                                          decoration: InputDecoration(
                                            hintText: 'e.g. Patient requested cancellation due to personal emergency',
                                            hintStyle: const TextStyle(
                                              fontSize: 13,
                                              color: AppTheme.textSecondaryColor,
                                            ),
                                            fillColor: const Color(0xFFF1F5F9),
                                            filled: true,
                                            contentPadding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 14,
                                            ),
                                            border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(10),
                                              borderSide: const BorderSide(color: AppTheme.borderColor),
                                            ),
                                            enabledBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(10),
                                              borderSide: const BorderSide(color: AppTheme.borderColor),
                                            ),
                                            focusedBorder: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(10),
                                              borderSide: const BorderSide(color: AppTheme.primaryColor, width: 1.5),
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
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                actions: [
                                  OutlinedButton(
                                      onPressed: () => DiscardDialogHelper.handleCancelOrDismiss(dialogCtx, isDirty: ctrl.text.trim().isNotEmpty),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppTheme.textSecondaryColor,
                                      side: const BorderSide(color: AppTheme.borderColor),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: const Text('Keep Appointment'),
                                  ),
                                  ElevatedButton(
                                    onPressed: () {
                                      if (formKey.validateAndScroll()) {
                                        cancelReason = ctrl.text.trim();
                                        Navigator.pop(dialogCtx);
                                      }
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.dangerColor,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: const Text('Cancel Appointment'),
                                  ),
                                ],
                                ),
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
                            } catch (e) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                            }
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          minimumSize: const Size(0, 36),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                        ),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ] else
                      const Text('-', style: TextStyle(color: Colors.grey, fontSize: 16)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionLabel(
    IconData icon,
    String label,
    Color color, {
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap ?? () {},
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTableHeader(
    String label, {
    IconData? icon,
    int flex = 1,
    double leftPadding = 0,
  }) {
    String translated = label;
    if (label == 'Time') {
      translated = context.tr('time', fallback: label);
    } else if (label == 'Date') {
      translated = context.tr('date', fallback: label);
    } else if (label == 'Patient') {
      translated = context.tr('patient_name', fallback: label);
    } else if (label == 'Department') {
      translated = context.tr('department', fallback: label);
    } else if (label == 'Doctor') {
      translated = context.tr('doctor', fallback: label);
    } else if (label == 'Type') {
      translated = context.tr('type', fallback: label);
    } else if (label == 'Reason') {
      translated = context.tr('reason', fallback: label);
    } else if (label == 'Status') {
      translated = context.tr('status', fallback: label);
    } else if (label == 'Actions') {
      translated = context.tr('actions', fallback: label);
    }

    final textWidget = Text(
      translated,
      style: AppTheme.tableHeadingTextStyle(context),
      overflow: TextOverflow.ellipsis,
    );

    Widget content;
    if (icon != null) {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: AppTheme.tableHeadingIconSize, color: AppTheme.getTableHeadingIconColor(context)),
          const SizedBox(width: 6),
          Flexible(child: textWidget),
        ],
      );
    } else {
      content = textWidget;
    }

    return Expanded(
      flex: flex,
      child: Padding(
        padding: EdgeInsets.only(left: leftPadding),
        child: content,
      ),
    );
  }

  Widget _buildAppointmentRow(AppointmentModel appt, int serialNo) {
    final id = appt.id!;
    final time = appt.appointmentTime;
    final date = appt.appointmentDate;
    final patientName = appt.patientName;
    final patientInitials = _getInitials(appt.patientName);
    final patientIdText = appt.patientDisplayId?.isNotEmpty == true
        ? appt.patientDisplayId!
        : appt.patientId.toString();
    final doctorName = appt.doctorName;
    UserModel? docModel;
    try {
      docModel = _doctors.firstWhere(
        (d) => (appt.doctorId != null && d.id == appt.doctorId) || _isSameDoctor(d.fullname, appt.doctorName),
      );
    } catch (_) {}
    final String? doctorDisplayId = (appt.doctorDisplayId != null &&
            appt.doctorDisplayId!.isNotEmpty &&
            !appt.doctorDisplayId!.startsWith('SPMC-AN'))
        ? appt.doctorDisplayId
        : (docModel?.staffUniqueId != null &&
                docModel!.staffUniqueId!.isNotEmpty &&
                !docModel.staffUniqueId!.startsWith('SPMC-AN')
            ? docModel.staffUniqueId
            : null);
    final type = appt.appointmentType;
    final department = appt.department;
    final reason = appt.reasonForVisit?.isNotEmpty == true ? appt.reasonForVisit! : 'N/A';
    final status = appt.status;
    final statusColor = AppTheme.getStatusTextColor(appt.status);
    final statusBg = AppTheme.getStatusBgColor(appt.status);
    final isRescheduled = appt.isRescheduled;
    final bool hasVitals = appt.bloodPressureSystolic != null && appt.temperature != null;
    final apptDt = DateFormatter.toDateTime(appt.appointmentDate);
    final bool isFuture = apptDt != null &&
        DateTime(apptDt.year, apptDt.month, apptDt.day)
            .isAfter(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day));

    final now = DateTime.now();
    bool isToday = false;
    try {
      final parts = date.split('/');
      if (parts.length == 3) {
        isToday = int.parse(parts[0]) == now.day &&
            int.parse(parts[1]) == now.month &&
            int.parse(parts[2]) == now.year;
      }
    } catch (_) {}

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        children: [
          Expanded(
            flex: 1,
            child: Text(
              '$serialNo',
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF4A5568),
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Row(
              children: [
                const Icon(
                  Icons.access_time,
                  size: 16,
                  color: Color(0xFF94A3B8),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    time,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 16,
                  color: Color(0xFF94A3B8),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isToday ? context.tr('today', fallback: 'Today') : _formatDate(date),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: const Color(0xFF475569),
                      fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
                if (isRescheduled) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3E8FF),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      context.tr('rescheduled', fallback: 'Resched'),
                      style: const TextStyle(
                        color: Color(0xFF9333EA),
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            flex: 4,
            child: Row(
              children: [
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppTheme.borderColor),
                  ),
                  child: CircleAvatar(
                    radius: 14,
                    backgroundColor: AppTheme.getAvatarColors(patientName)['bg'],
                    child: Text(
                      patientInitials,
                      style: TextStyle(
                        fontSize: 10,
                        color: AppTheme.getAvatarColors(patientName)['text'],
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              TamilTransliterationHelper.translate(context, patientName),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          if (appt.tokenNumber != null) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: AppTheme.primaryColor.withOpacity(0.25)),
                              ),
                              child: Text(
                                'T#${appt.tokenNumber}',
                                style: const TextStyle(
                                  color: AppTheme.primaryColor,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        patientIdText,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF64748B),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.only(right: 12.0),
              child: Text(
                _getTranslatedDepartment(department),
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFF3B82F6),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Row(
              children: [
                const Icon(
                  Icons.medical_services_outlined,
                  size: 16,
                  color: Color(0xFF94A3B8),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          doctorName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: Color(0xFF475569),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (doctorDisplayId != null && doctorDisplayId.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            doctorDisplayId,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF64748B),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.only(right: 12.0),
              child: Text(
                _getTranslatedApptType(type),
                style: TextStyle(
                  fontSize: 13,
                  color: type == 'Emergency'
                      ? Colors.red
                      : const Color(0xFF64748B),
                  fontWeight: type == 'Emergency'
                      ? FontWeight.bold
                      : FontWeight.w500,
                ),
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Tooltip(
              message: reason,
              child: Text(
                reason,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: statusBg,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                _getTranslatedStatus(status),
                style: TextStyle(
                  color: statusColor,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.only(left: 8.0),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _buildActionLabel(
                    Icons.visibility_outlined,
                    context.tr('view', fallback: 'View'),
                    const Color(0xFF3182CE),
                    onTap: () => _openViewDetailsDialog(context, appt),
                  ),
                  if (status == 'Pending Nurse Review' ||
                      status == 'Awaiting Patient Selection')
                    _buildActionLabel(
                      Icons.cancel_outlined,
                      'Cancel',
                      const Color(0xFFDC2626),
                      onTap: () => _rejectPendingRequest(appt),
                    ),
                  if (status == 'Confirmed' || status == 'Scheduled') ...[
                    _buildActionLabel(
                      Icons.how_to_reg_outlined,
                      context.tr('check_in', fallback: 'Check In'),
                      const Color(0xFF0F766E),
                      onTap: () => _checkInAppointment(appt),
                    ),
                  ],
                  if (Provider.of<AuthProvider>(context, listen: false).user?.role.toLowerCase() != 'nurse' &&
                      (status == 'Waiting' ||
                       status == 'Confirmed' ||
                       status == 'Scheduled' ||
                       status == 'Booked' ||
                       status == 'Checked In' ||
                       status == 'Checked-in' ||
                       status == 'Arrived')) ...[
                    _buildActionLabel(
                      Icons.play_arrow_outlined,
                      'Start Consult',
                      AppTheme.secondaryColor,
                      onTap: () => _startConsultation(appt),
                    ),
                  ],
                  if (status == 'Checked In' || status == 'Checked-in') ...[
                    _buildActionLabel(
                      Icons.monitor_heart_outlined,
                      'Vitals',
                      const Color(0xFF0F766E),
                      onTap: () => _checkInAppointment(appt),
                    ),
                  ],
                  if (Provider.of<AuthProvider>(context, listen: false).user?.role.toLowerCase() != 'nurse' &&
                      status != 'Cancelled') ...[
                    _buildActionLabel(
                      (appt.billingPaymentStatus == 'Paid' || appt.consultationFee == 0)
                          ? Icons.receipt_long_outlined
                          : Icons.payment_outlined,
                      (appt.billingPaymentStatus == 'Paid' || appt.consultationFee == 0)
                          ? 'Receipt'
                          : 'Collect Fee',
                      (appt.billingPaymentStatus == 'Paid' || appt.consultationFee == 0)
                          ? const Color(0xFF16A34A)
                          : const Color(0xFFD97706),
                      onTap: () {
                        BillingReceiptDialog.show(
                          context,
                          appointmentId: appt.id,
                          onPaymentSuccess: _fetchData,
                        );
                      },
                    ),
                  ],
                  if (status == 'Confirmed' ||
                      status == 'Scheduled' ||
                      status == 'Checked In' ||
                      status == 'Checked-in') ...[
                    if (!hasVitals && !isFuture) ...[
                      _buildActionLabel(
                        Icons.monitor_heart_outlined,
                        context.tr('add_vitals', fallback: 'Add Vitals'),
                        const Color(0xFF0F766E),
                        onTap: () => _openVitalsEntryDialog(context, appt),
                      ),
                    ],
                    _buildActionLabel(
                      Icons.cancel_outlined,
                      context.tr('cancel', fallback: 'Cancel'),
                      Colors.redAccent,
                      onTap: () async {
                        String? cancelReason;
                        await showDialog(
                          context: context,
                            barrierDismissible: false,
                          builder: (dialogCtx) {
                            final ctrl = TextEditingController();
                            final formKey = GlobalKey<FormState>();
                              return PopScope(
                                canPop: false,
                                onPopInvokedWithResult: (didPop, result) {
                                  if (didPop) return;
                                  DiscardDialogHelper.handleCancelOrDismiss(dialogCtx, isDirty: ctrl.text.trim().isNotEmpty);
                                },
                                child: AlertDialog(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              title: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: AppTheme.dangerColor.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(
                                      Icons.cancel_outlined,
                                      color: AppTheme.dangerColor,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  const Text(
                                    'Cancel Appointment',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  ),
                                ],
                              ),
                              content: SizedBox(
                                width: 400,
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
                                          color: AppTheme.textSecondaryColor,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      const Text(
                                        'Reason for Cancellation *',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          color: AppTheme.textPrimaryColor,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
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
                                        validator: (val) {
                                          final v = val?.trim() ?? '';
                                          if (v.isEmpty) {
                                            return 'Please enter a cancellation reason';
                                          }
                                          if (v.length < 3) {
                                            return 'Reason must be at least 3 characters';
                                          }
                                          if (v.length > 200) {
                                            return 'Reason cannot exceed 200 characters';
                                          }
                                          if (!RegExp(r'[a-zA-Z]').hasMatch(v)) {
                                            return 'Reason must contain alphabetic characters';
                                          }
                                          return null;
                                        },
                                        decoration: InputDecoration(
                                          hintText: 'e.g. Patient requested cancellation due to personal emergency',
                                          hintStyle: const TextStyle(
                                            fontSize: 13,
                                            color: AppTheme.textSecondaryColor,
                                          ),
                                          fillColor: const Color(0xFFF1F5F9),
                                          filled: true,
                                          contentPadding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 14,
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(10),
                                            borderSide: const BorderSide(color: AppTheme.borderColor),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(10),
                                            borderSide: const BorderSide(color: AppTheme.borderColor),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(10),
                                            borderSide: const BorderSide(color: AppTheme.primaryColor, width: 1.5),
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
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              actions: [
                                OutlinedButton(
                                      onPressed: () => DiscardDialogHelper.handleCancelOrDismiss(dialogCtx, isDirty: ctrl.text.trim().isNotEmpty),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppTheme.textSecondaryColor,
                                    side: const BorderSide(color: AppTheme.borderColor),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: const Text('Keep Appointment'),
                                ),
                                ElevatedButton(
                                  onPressed: () {
                                    if (formKey.validateAndScroll()) {
                                      cancelReason = ctrl.text.trim();
                                      Navigator.pop(dialogCtx);
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.dangerColor,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  child: const Text('Cancel Appointment'),
                                ),
                              ],
                                ),
                              );
                          },
                        );
                        if (cancelReason != null) {
                          try {
                            await _appointmentController.updateStatus(
                              id,
                              'Cancelled',
                              cancellationReason: cancelReason,
                            );
                            _fetchData();
                          } catch (e) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
                          }
                        }
                      },
                    ),
                  ] else
                    const Text('-', style: TextStyle(color: Colors.grey, fontSize: 16)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaginationControls(int totalPages, bool isMobile) {
    if (totalPages <= 1) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            context.pageOfTotal(_currentPage + 1, totalPages),
            style: const TextStyle(
              fontSize: 13,
              color: AppTheme.textSecondaryColor,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 16),
          OutlinedButton(
            onPressed: _currentPage > 0
                ? () => setState(() => _currentPage--)
                : null,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(80, 36),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              side: BorderSide(
                color: _currentPage > 0
                    ? AppTheme.primaryColor
                    : AppTheme.borderColor,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.chevron_left, size: 18),
                Text(context.tr('prev', fallback: 'Prev')),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: _currentPage < totalPages - 1
                ? () => setState(() => _currentPage++)
                : null,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(80, 36),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              side: BorderSide(
                color: _currentPage < totalPages - 1
                    ? AppTheme.primaryColor
                    : AppTheme.borderColor,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(context.tr('next', fallback: 'Next')),
                const Icon(Icons.chevron_right, size: 18),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
