import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../utils/app_theme.dart';
import '../utils/date_formatter.dart';
import '../models/appointment_model.dart';
import '../controllers/appointment_controller.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import 'billing_receipt_dialog.dart';

class AppointmentDetailsDialog extends StatefulWidget {
  final AppointmentModel appointment;
  final bool editVitalsOnly;
  final VoidCallback? onRefresh;

  const AppointmentDetailsDialog({
    super.key,
    required this.appointment,
    this.editVitalsOnly = false,
    this.onRefresh,
  });

  @override
  State<AppointmentDetailsDialog> createState() => _AppointmentDetailsDialogState();
}

class _AppointmentDetailsDialogState extends State<AppointmentDetailsDialog> {
  final _appointmentController = AppointmentController();
  final _formKey = GlobalKey<FormState>();
  
  late TextEditingController _systolicCtrl;
  late TextEditingController _diastolicCtrl;
  late TextEditingController _sugarCtrl;
  late TextEditingController _tempCtrl;
  late TextEditingController _complaintsCtrl;
  
  bool _isSaving = false;
  late bool _editingVitalsMode;

  // Nurse Review / Availability state for pending requests
  bool _checkingAvailability = false;
  bool? _isSlotAvailable;
  String _availabilityReason = '';
  List<String> _availableSlotsForPickedDate = [];
  DateTime _suggestDate = DateTime.now().add(const Duration(days: 1));
  final List<Map<String, String>> _selectedAlternatives = [];
  bool _submittingReview = false;

  bool get _isPendingRequest =>
      widget.appointment.status == 'Pending Nurse Review' ||
      widget.appointment.status == 'Awaiting Patient Selection';

  bool get _isFutureAppointment {
    final apptDate = DateFormatter.toDateTime(widget.appointment.appointmentDate);
    if (apptDate == null) return false;
    final now = DateTime.now();
    final todayMidnight = DateTime(now.year, now.month, now.day);
    final apptMidnight = DateTime(apptDate.year, apptDate.month, apptDate.day);
    return apptMidnight.isAfter(todayMidnight);
  }

  bool get _isDirty {
    if (!_editingVitalsMode) return false;
    return _systolicCtrl.text.trim() != (widget.appointment.bloodPressureSystolic?.toString() ?? '') ||
        _diastolicCtrl.text.trim() != (widget.appointment.bloodPressureDiastolic?.toString() ?? '') ||
        _sugarCtrl.text.trim() != (widget.appointment.sugarLevel?.toString() ?? '') ||
        _tempCtrl.text.trim() != (widget.appointment.temperature?.toString() ?? '') ||
        _complaintsCtrl.text.trim() != (widget.appointment.reasonForVisit ?? '');
  }

  @override
  void initState() {
    super.initState();
    _editingVitalsMode = widget.editVitalsOnly && !_isFutureAppointment;
    
    _systolicCtrl = TextEditingController(text: widget.appointment.bloodPressureSystolic?.toString() ?? '');
    _diastolicCtrl = TextEditingController(text: widget.appointment.bloodPressureDiastolic?.toString() ?? '');
    _sugarCtrl = TextEditingController(text: widget.appointment.sugarLevel?.toString() ?? '');
    _tempCtrl = TextEditingController(text: widget.appointment.temperature?.toString() ?? '');
    _complaintsCtrl = TextEditingController(text: widget.appointment.reasonForVisit ?? '');

    if (_isPendingRequest) {
      _suggestDate =
          DateFormatter.toDateTime(widget.appointment.appointmentDate) ??
          DateTime.now().add(const Duration(days: 1));
      for (final s in widget.appointment.suggestedSlots) {
        _selectedAlternatives.add({
          'date': '${s['date'] ?? ''}',
          'time': '${s['time'] ?? ''}',
        });
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _checkRequestedSlotAvailability();
      });
    }
  }

  Future<void> _checkRequestedSlotAvailability() async {
    if (!mounted) return;
    setState(() => _checkingAvailability = true);
    try {
      final res = await _appointmentController.checkDoctorAvailability(
        doctorId: widget.appointment.doctorId,
        doctorName: widget.appointment.doctorName,
        date: widget.appointment.appointmentDate,
        time: widget.appointment.appointmentTime,
        excludeAppointmentId: widget.appointment.id,
      );
      if (!mounted) return;
      final reqSlot = res['requested_slot'] as Map<String, dynamic>?;
      final isAvail = reqSlot?['available'] == true;
      final reason = (reqSlot?['reason'] ?? res['reason'] ?? '').toString();
      final slots =
          (res['available_slots'] as List?)?.map((e) => e.toString()).toList() ??
          [];
      setState(() {
        _isSlotAvailable = isAvail;
        _availabilityReason = reason;
        _availableSlotsForPickedDate = slots;
        _checkingAvailability = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSlotAvailable = false;
        _availabilityReason = e.toString().replaceAll('Exception: ', '');
        _availableSlotsForPickedDate = [];
        _checkingAvailability = false;
      });
    }
  }

  Future<void> _loadSlotsForSuggestDate(DateTime d) async {
    if (!mounted) return;
    setState(() => _checkingAvailability = true);
    try {
      final dStr = DateFormat('yyyy-MM-dd').format(d);
      final res = await _appointmentController.checkDoctorAvailability(
        doctorId: widget.appointment.doctorId,
        doctorName: widget.appointment.doctorName,
        date: dStr,
      );
      if (!mounted) return;
      setState(() {
        _availableSlotsForPickedDate =
            (res['available_slots'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            [];
        _checkingAvailability = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _availableSlotsForPickedDate = [];
        _checkingAvailability = false;
      });
    }
  }

  Future<void> _confirmPendingAppointment() async {
    if (_submittingReview || widget.appointment.id == null) return;
    setState(() => _submittingReview = true);
    try {
      await _appointmentController.nurseReviewAppointment(
        appointmentId: widget.appointment.id!,
        action: 'confirm',
      );
      if (!mounted) return;
      widget.onRefresh?.call();
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Confirmed ${widget.appointment.patientName}\'s appointment.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _submittingReview = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _sendSuggestedAlternatives() async {
    if (_submittingReview ||
        widget.appointment.id == null ||
        _selectedAlternatives.isEmpty) {
      return;
    }
    setState(() => _submittingReview = true);
    try {
      await _appointmentController.nurseReviewAppointment(
        appointmentId: widget.appointment.id!,
        action: 'suggest_alternatives',
        suggestedSlots: _selectedAlternatives,
      );
      if (!mounted) return;
      widget.onRefresh?.call();
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Alternative time slots sent to patient.'),
          backgroundColor: Colors.indigo,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _submittingReview = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _cancelPendingRequest() async {
    if (_submittingReview || widget.appointment.id == null) return;
    final reasonCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Appointment Request'),
        content: TextField(
          controller: reasonCtrl,
          decoration: const InputDecoration(
            labelText: 'Reason',
            hintText: 'Optional reason for cancellation',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Back'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel Request'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _submittingReview = true);
    try {
      await _appointmentController.nurseReviewAppointment(
        appointmentId: widget.appointment.id!,
        action: 'reject',
        reason: reasonCtrl.text.trim().isEmpty
            ? 'Cancelled by Nurse'
            : reasonCtrl.text.trim(),
      );
      if (!mounted) return;
      widget.onRefresh?.call();
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Appointment request cancelled and any reserved coins released.'),
          backgroundColor: Colors.orange,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _submittingReview = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  void dispose() {
    _systolicCtrl.dispose();
    _diastolicCtrl.dispose();
    _sugarCtrl.dispose();
    _tempCtrl.dispose();
    _complaintsCtrl.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> parseTimeline() {
    final List<Map<String, dynamic>> timeline = [];
    final changes = widget.appointment.changesLog;
    if (changes is Map) {
      changes.forEach((key, value) {
        if (value is Map && value.containsKey('status')) {
          final statusVal = value['status'];
          if (statusVal is Map && statusVal.containsKey('to')) {
            final toStatus = statusVal['to'];
            try {
              final dt = DateTime.parse(key.toString()).toLocal();
              timeline.add({
                'status': toStatus,
                'timestamp': dt,
              });
            } catch (_) {}
          }
        }
      });
    }

    // Sort timeline chronologically (ascending)
    timeline.sort((a, b) => (a['timestamp'] as DateTime).compareTo(b['timestamp'] as DateTime));

    // If timeline is empty, fall back to initial state (Confirmed) at creation time
    if (timeline.isEmpty) {
      DateTime dt = DateTime.now();
      if (widget.appointment.createdAt != null) {
        try {
          dt = DateTime.parse(widget.appointment.createdAt!).toLocal();
        } catch (_) {}
      }
      timeline.add({
        'status': 'Confirmed',
        'timestamp': dt,
      });
    }

    return timeline;
  }

  Future<void> _saveVitals() async {
    if (_isFutureAppointment) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Vitals cannot be entered or saved for future-dated appointments.'),
            backgroundColor: AppTheme.dangerColor,
          ),
        );
      }
      return;
    }

    if (!_formKey.validateAndScroll()) return;

    setState(() => _isSaving = true);
    try {
      final vitalsData = {
        'blood_pressure_systolic': _systolicCtrl.text.trim().isNotEmpty ? int.parse(_systolicCtrl.text.trim()) : null,
        'blood_pressure_diastolic': _diastolicCtrl.text.trim().isNotEmpty ? int.parse(_diastolicCtrl.text.trim()) : null,
        'sugar_level': _sugarCtrl.text.trim().isNotEmpty ? double.parse(_sugarCtrl.text.trim()) : null,
        'temperature': _tempCtrl.text.trim().isNotEmpty ? double.parse(_tempCtrl.text.trim()) : null,
        'reason_for_visit': _complaintsCtrl.text.trim(),
      };

      await _appointmentController.updateVitals(widget.appointment.id!, vitalsData);

      if (widget.appointment.status == 'Confirmed' ||
          widget.appointment.status == 'Checked-in' ||
          widget.appointment.status == 'Checked In') {
        await _appointmentController.updateStatus(widget.appointment.id!, 'Waiting');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Vitals updated successfully.'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true); // Return true to trigger refresh
        if (widget.onRefresh != null) widget.onRefresh!();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving vitals: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isMobile = MediaQuery.of(context).size.width < 768;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) async {
        if (didPop) return;
        DiscardDialogHelper.handleCancelOrDismiss(context, isDirty: _isDirty);
      },
      child: Dialog(
        insetPadding: EdgeInsets.symmetric(
          horizontal: isMobile ? 16 : 40,
          vertical: 20,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 24,
        backgroundColor: Colors.white,
        child: Container(
          width: double.infinity,
          constraints: BoxConstraints(
            maxWidth: 640,
            maxHeight: MediaQuery.of(context).size.height * 0.88,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            // Dialog Header
            _buildHeader(isMobile),
            const Divider(height: 1),

            // Scrollable Body
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(isMobile ? 16 : 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Patient Details
                      _buildSectionHeader('Patient Details', Icons.person_outline),
                      _buildPatientDetailsCard(isMobile),
                      const SizedBox(height: 24),

                      // 2. Appointment Details
                      _buildSectionHeader('Appointment Details', Icons.calendar_today_outlined),
                      _buildAppointmentDetailsCard(isMobile),
                      const SizedBox(height: 24),

                      // 3. Doctor Details
                      _buildSectionHeader('Doctor Details', Icons.medical_services_outlined),
                      _buildDoctorDetailsCard(isMobile),
                      const SizedBox(height: 24),

                      // 4. Vital Details
                      _buildSectionHeader(
                        _editingVitalsMode ? 'Enter Vital Details' : 'Vital Details',
                        Icons.monitor_heart_outlined,
                        trailing: _isFutureAppointment
                            ? Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.5)),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.lock_outline, size: 12, color: Color(0xFFB45309)),
                                    SizedBox(width: 4),
                                    Text(
                                      'Locked (Future Date)',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFFB45309),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : (!_editingVitalsMode && widget.appointment.status == 'Confirmed'
                                ? TextButton.icon(
                                    onPressed: () => setState(() => _editingVitalsMode = true),
                                    icon: const Icon(Icons.edit, size: 14),
                                    label: const Text('Add/Edit Vitals', style: TextStyle(fontSize: 12)),
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppTheme.primaryColor,
                                      padding: EdgeInsets.zero,
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  )
                                : null),
                      ),
                      _buildVitalsCard(isMobile),
                      const SizedBox(height: 24),

                      // 4b. Nurse Review & Doctor Availability (when Pending / Awaiting Selection)
                      if (_isPendingRequest) ...[
                        _buildSectionHeader(
                          'Doctor Availability & Nurse Review',
                          Icons.event_available_outlined,
                        ),
                        _buildNurseReviewSection(),
                        const SizedBox(height: 24),
                      ],

                      // 5. Status Timeline
                      _buildSectionHeader('Status Timeline', Icons.history),
                      _buildTimelineSection(),
                      const SizedBox(height: 24),

                      // 6. Cancellation Details (only when Cancelled)
                      if (widget.appointment.status == 'Cancelled') ...[
                        _buildCancellationSection(),
                        const SizedBox(height: 16),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1),

            // Dialog Actions
            _buildActions(),
          ],
        ),
      ),
    ),
  );
}

  Widget _buildHeader(bool isMobile) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 16 : 24,
        vertical: isMobile ? 14 : 18,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: (_editingVitalsMode ? const Color(0xFF0F766E) : AppTheme.primaryColor).withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              _editingVitalsMode ? Icons.monitor_heart : Icons.visibility_outlined,
              color: _editingVitalsMode ? const Color(0xFF0F766E) : AppTheme.primaryColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _editingVitalsMode ? 'Add Patient Vitals' : 'Appointment Information',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
                if (_editingVitalsMode)
                  const Text(
                    'Fill vitals below. Other fields are locked.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => DiscardDialogHelper.handleCancelOrDismiss(context, isDirty: _isDirty),
            icon: const Icon(Icons.close, size: 20, color: Color(0xFF94A3B8)),
            splashRadius: 20,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 18, color: const Color(0xFF64748B)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Color(0xFF334155),
              ),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing,
          ]
        ],
      ),
    );
  }

  Widget _buildPatientDetailsCard(bool isMobile) {
    final patientName = widget.appointment.patientName.trim().isNotEmpty
        ? widget.appointment.patientName
        : 'N/A';
    final patientId = widget.appointment.patientDisplayId?.trim().isNotEmpty == true
        ? widget.appointment.patientDisplayId!
        : 'N/A';
    final mobileNumber = widget.appointment.patientPhone?.trim().isNotEmpty == true
        ? widget.appointment.patientPhone!
        : 'N/A';
    final gender = widget.appointment.patientGender?.trim().isNotEmpty == true
        ? widget.appointment.patientGender!
        : 'N/A';

    return _buildCard(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildInfoItem(
                  'Full Name',
                  patientName,
                  icon: Icons.person_outline,
                ),
              ),
              Expanded(
                child: _buildInfoItem(
                  'ID',
                  patientId,
                  icon: Icons.badge_outlined,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildInfoItem(
                  'Mobile Number',
                  mobileNumber,
                  icon: Icons.phone_outlined,
                ),
              ),
              Expanded(
                child: _buildInfoItem(
                  'Gender',
                  gender,
                  icon: Icons.transgender_outlined,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAppointmentDetailsCard(bool isMobile) {
    final status = widget.appointment.status == 'Checked-in'
        ? 'Confirmed'
        : widget.appointment.status;
    final statusColor = AppTheme.getStatusTextColor(status);
    final statusBg = AppTheme.getStatusBgColor(status);

    return _buildCard(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildInfoItem(
                  'Date',
                  widget.appointment.appointmentDate,
                  icon: Icons.calendar_today_outlined,
                ),
              ),
              Expanded(
                child: _buildInfoItem(
                  'Time Slot',
                  widget.appointment.appointmentTime,
                  icon: Icons.access_time,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildInfoItem(
                  'Type',
                  widget.appointment.appointmentType,
                  icon: Icons.merge_type_outlined,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Status',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: statusColor.withOpacity(0.2)),
                          ),
                          child: Text(
                            status,
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (widget.appointment.isRescheduled)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF3E8FF),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: const Color(0xFF9333EA).withOpacity(0.2)),
                            ),
                            child: const Text(
                              'Rescheduled',
                              style: TextStyle(
                                color: Color(0xFF9333EA),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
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
                child: _buildInfoItem(
                  'Consultation Fee',
                  widget.appointment.isFollowup
                      ? '₹0.00 (Free Follow-up)'
                      : '₹${(widget.appointment.consultationFee ?? 300).toStringAsFixed(2)}',
                  icon: Icons.payments_outlined,
                ),
              ),
              Expanded(
                child: _buildInfoItem(
                  'OP Billing & Status',
                  widget.appointment.opInvoiceNumber != null
                      ? '${widget.appointment.opInvoiceNumber} • ${widget.appointment.billingPaymentStatus ?? "Unpaid"}'
                      : (widget.appointment.isFollowup
                          ? 'Settled (Free Follow-up)'
                          : (widget.appointment.billingPaymentStatus ?? 'Pending Payment')),
                  icon: Icons.receipt_long_outlined,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDoctorDetailsCard(bool isMobile) {
    final docId = (widget.appointment.doctorDisplayId?.trim().isNotEmpty == true &&
            !widget.appointment.doctorDisplayId!.startsWith('SPMC-AN'))
        ? widget.appointment.doctorDisplayId!
        : 'N/A';

    if (isMobile) {
      return _buildCard(
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildInfoItem(
                    'Doctor Name',
                    widget.appointment.doctorName,
                    icon: Icons.person_outline,
                  ),
                ),
                Expanded(
                  child: _buildInfoItem(
                    'Doctor ID',
                    docId,
                    icon: Icons.badge_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildInfoItem(
                    'Department',
                    widget.appointment.department,
                    icon: Icons.business_outlined,
                  ),
                ),
                const Spacer(),
              ],
            ),
          ],
        ),
      );
    }

    return _buildCard(
      child: Row(
        children: [
          Expanded(
            child: _buildInfoItem(
              'Doctor Name',
              widget.appointment.doctorName,
              icon: Icons.person_outline,
            ),
          ),
          Expanded(
            child: _buildInfoItem(
              'Doctor ID',
              docId,
              icon: Icons.badge_outlined,
            ),
          ),
          Expanded(
            child: _buildInfoItem(
              'Department',
              widget.appointment.department,
              icon: Icons.business_outlined,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVitalsCard(bool isMobile) {
    if (_editingVitalsMode) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFFFAFAFA),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          children: [
            if (_isFutureAppointment) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline, color: Color(0xFFD97706), size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Vitals collection is disabled for future-dated appointments. Vitals can only be entered on or after the scheduled appointment date (${widget.appointment.appointmentDate}).',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF92400E),
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (isMobile) ...[
              _buildVitalInputField(
                controller: _systolicCtrl,
                label: 'BP Systolic (mmHg) *',
                hint: 'e.g. 120',
                isNumeric: true,
                enabled: !_isFutureAppointment,
                validator: (val) {
                  final text = val?.trim() ?? '';
                  if (text.isEmpty) return 'Please enter BP systolic';
                  final num = int.tryParse(text);
                  if (num == null) return 'BP Systolic must be an integer';
                  if (num == 0) return 'BP Systolic cannot be 0';
                  if (num < 90 || num > 300) return 'BP Systolic must be between 90 and 300 mmHg';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              _buildVitalInputField(
                controller: _diastolicCtrl,
                label: 'BP Diastolic (mmHg) *',
                hint: 'e.g. 80',
                isNumeric: true,
                enabled: !_isFutureAppointment,
                validator: (val) {
                  final text = val?.trim() ?? '';
                  if (text.isEmpty) return 'Please enter BP diastolic';
                  final num = int.tryParse(text);
                  if (num == null) return 'BP Diastolic must be an integer';
                  if (num == 0) return 'BP Diastolic cannot be 0';
                  if (num < 50 || num > 180) return 'BP Diastolic must be between 50 and 180 mmHg';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              _buildVitalInputField(
                controller: _sugarCtrl,
                label: 'Sugar Level (mg/dL) *',
                hint: 'e.g. 95',
                isNumeric: true,
                enabled: !_isFutureAppointment,
                validator: (val) {
                  final text = val?.trim() ?? '';
                  if (text.isEmpty) return 'Please enter sugar level';
                  final num = double.tryParse(text);
                  if (num == null) return 'Sugar Level must be a number';
                  if (num == 0) return 'Sugar Level cannot be 0';
                  if (num < 30 || num > 600) return 'Sugar Level must be between 30 and 600 mg/dL';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              _buildVitalInputField(
                controller: _tempCtrl,
                label: 'Temperature (°F) *',
                hint: 'e.g. 98.6',
                isNumeric: true,
                enabled: !_isFutureAppointment,
                validator: (val) {
                  final text = val?.trim() ?? '';
                  if (text.isEmpty) return 'Please enter temperature';
                  final num = double.tryParse(text);
                  if (num == null) return 'Temperature must be a number';
                  if (num == 0) return 'Temperature cannot be 0';
                  if (num < 90 || num > 115) return 'Temperature must be between 90 and 115 °F';
                  return null;
                },
              ),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    child: _buildVitalInputField(
                      controller: _systolicCtrl,
                      label: 'BP Systolic (mmHg) *',
                      hint: 'e.g. 120',
                      isNumeric: true,
                      enabled: !_isFutureAppointment,
                      validator: (val) {
                        final text = val?.trim() ?? '';
                        if (text.isEmpty) return 'Please enter BP systolic';
                        final num = int.tryParse(text);
                        if (num == null) return 'BP Systolic must be an integer';
                        if (num == 0) return 'BP Systolic cannot be 0';
                        if (num < 90 || num > 300) return 'BP Systolic must be between 90 and 300 mmHg';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildVitalInputField(
                      controller: _diastolicCtrl,
                      label: 'BP Diastolic (mmHg) *',
                      hint: 'e.g. 80',
                      isNumeric: true,
                      enabled: !_isFutureAppointment,
                      validator: (val) {
                        final text = val?.trim() ?? '';
                        if (text.isEmpty) return 'Please enter BP diastolic';
                        final num = int.tryParse(text);
                        if (num == null) return 'BP Diastolic must be an integer';
                        if (num == 0) return 'BP Diastolic cannot be 0';
                        if (num < 50 || num > 180) return 'BP Diastolic must be between 50 and 180 mmHg';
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
                    child: _buildVitalInputField(
                      controller: _sugarCtrl,
                      label: 'Sugar Level (mg/dL) *',
                      hint: 'e.g. 95',
                      isNumeric: true,
                      enabled: !_isFutureAppointment,
                      validator: (val) {
                        final text = val?.trim() ?? '';
                        if (text.isEmpty) return 'Please enter sugar level';
                        final num = double.tryParse(text);
                        if (num == null) return 'Sugar Level must be a number';
                        if (num == 0) return 'Sugar Level cannot be 0';
                        if (num < 30 || num > 600) return 'Sugar Level must be between 30 and 600 mg/dL';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildVitalInputField(
                      controller: _tempCtrl,
                      label: 'Temperature (°F) *',
                      hint: 'e.g. 98.6',
                      isNumeric: true,
                      enabled: !_isFutureAppointment,
                      validator: (val) {
                        final text = val?.trim() ?? '';
                        if (text.isEmpty) return 'Please enter temperature';
                        final num = double.tryParse(text);
                        if (num == null) return 'Temperature must be a number';
                        if (num == 0) return 'Temperature cannot be 0';
                        if (num < 90 || num > 115) return 'Temperature must be between 90 and 115 °F';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            _buildVitalInputField(
              controller: _complaintsCtrl,
              label: 'Reason for Visit *',
              hint: 'Describe patient complaints...',
              maxLines: 3,
              enabled: !_isFutureAppointment,
              validator: (val) {
                if (val == null || val.trim().isEmpty) return 'Please enter reason for visit';
                return null;
              },
            ),
          ],
        ),
      );
    }

    final bpSystolic = widget.appointment.bloodPressureSystolic;
    final bpDiastolic = widget.appointment.bloodPressureDiastolic;
    final sugar = widget.appointment.sugarLevel;
    final temp = widget.appointment.temperature;
    final complaints = widget.appointment.reasonForVisit;

    return _buildCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_isFutureAppointment) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, color: Color(0xFFD97706), size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Vitals collection is disabled for future-dated appointments. Vitals can only be entered on or after the scheduled appointment date (${widget.appointment.appointmentDate}).',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF92400E),
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          Row(
            children: [
              Expanded(
                child: _buildInfoItem(
                  'Blood Pressure',
                  (bpSystolic != null && bpDiastolic != null) ? '$bpSystolic / $bpDiastolic mmHg' : 'Not Entered',
                  icon: Icons.speed,
                  textColor: (bpSystolic == null) ? const Color(0xFF94A3B8) : null,
                ),
              ),
              Expanded(
                child: _buildInfoItem(
                  'Sugar Level',
                  sugar != null ? '$sugar mg/dL' : 'Not Entered',
                  icon: Icons.bloodtype_outlined,
                  textColor: sugar == null ? const Color(0xFF94A3B8) : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildInfoItem(
                  'Temperature',
                  temp != null ? '$temp °F' : 'Not Entered',
                  icon: Icons.thermostat_outlined,
                  textColor: temp == null ? const Color(0xFF94A3B8) : null,
                ),
              ),
              const Expanded(child: SizedBox()),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 12),
          const Text(
            'Reason for Visit',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 6),
          Text(
            complaints?.isNotEmpty == true ? complaints! : 'None provided.',
            style: TextStyle(
              fontSize: 13,
              color: complaints?.isNotEmpty == true ? AppTheme.textPrimaryColor : const Color(0xFF94A3B8),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVitalInputField({
    required TextEditingController controller,
    required String label,
    required String hint,
    bool isNumeric = false,
    int maxLines = 1,
    bool enabled = true,
    String? Function(String?)? validator,
  }) {
    final bool hasAsterisk = label.endsWith(' *');
    final String displayLabel = hasAsterisk ? label.substring(0, label.length - 2) : label;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: displayLabel,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: enabled ? const Color(0xFF475569) : const Color(0xFF94A3B8),
            ),
            children: (hasAsterisk && enabled)
                ? const [
                    TextSpan(
                      text: ' *',
                      style: TextStyle(color: Colors.red),
                    ),
                  ]
                : const [],
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          enabled: enabled,
          readOnly: !enabled,
          keyboardType: isNumeric ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
          maxLines: maxLines,
          style: TextStyle(
            fontSize: 13,
            color: enabled ? AppTheme.textPrimaryColor : const Color(0xFF64748B),
          ),
          inputFormatters: isNumeric
              ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))]
              : null,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            fillColor: enabled ? Colors.white : const Color(0xFFF1F5F9),
            filled: true,
            errorMaxLines: 2,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: AppTheme.primaryColor, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: AppTheme.dangerColor, width: 1),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: AppTheme.dangerColor, width: 1.5),
            ),
            errorStyle: const TextStyle(fontSize: 11, color: AppTheme.dangerColor),
          ),
          validator: enabled ? validator : null,
        ),
      ],
    );
  }

  Widget _buildTimelineSection() {
    // 1. Get parsed logged timeline states
    final timeline = parseTimeline();
    final Map<String, DateTime> completedStates = {};
    for (var item in timeline) {
      completedStates[item['status']] = item['timestamp'] as DateTime;
    }

    // Happy path order
    final happyPath = ['Confirmed', 'Waiting', 'In Consultation', 'Completed'];
    
    // Determine the sequence of states to display
    final currentStatus = widget.appointment.status;
    final List<String> statesToShow = [];
    final bool isHappyPath = happyPath.contains(currentStatus);

    if (isHappyPath) {
      statesToShow.addAll(happyPath);
    } else {
      // For Cancelled or No Show, show the history of what actually occurred
      statesToShow.add('Confirmed');
      for (var item in timeline) {
        if (item['status'] != 'Confirmed' && !statesToShow.contains(item['status'])) {
          statesToShow.add(item['status']);
        }
      }
      if (!statesToShow.contains(currentStatus)) {
        statesToShow.add(currentStatus);
      }
    }

    // Helper to find if state is completed or passed
    bool isStateCompleted(String state) {
      if (state == currentStatus) return true;
      if (completedStates.containsKey(state)) return true;
      if (isHappyPath && happyPath.contains(state)) {
        final stateIdx = happyPath.indexOf(state);
        final currentIdx = happyPath.indexOf(currentStatus);
        return stateIdx <= currentIdx;
      }
      return state == 'Confirmed';
    }

    // Helper to get fallback timestamp for completed state if not in logs
    DateTime getFallbackTimestamp(String state) {
      if (completedStates.containsKey(state)) {
        return completedStates[state]!;
      }
      // Prioritize overrideAt for terminal states
      if (state == 'Cancelled' || state == 'No-Show' || state == 'No Show') {
        if (widget.appointment.overrideAt != null) {
          try {
            return DateTime.parse(widget.appointment.overrideAt!).toLocal();
          } catch (_) {}
        }
      }
      // Use appointment creation time as Confirmed fallback, update time for others
      if (state == 'Confirmed' && widget.appointment.createdAt != null) {
        try {
          return DateTime.parse(widget.appointment.createdAt!).toLocal();
        } catch (_) {}
      }
      if (widget.appointment.updatedAt != null) {
        try {
          return DateTime.parse(widget.appointment.updatedAt!).toLocal();
        } catch (_) {}
      }
      return DateTime.now();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(statesToShow.length, (index) {
          final String status = statesToShow[index];
          final bool isCompleted = isStateCompleted(status);
          final bool isCurrent = status == currentStatus;
          final isLast = index == statesToShow.length - 1;

          // Determine circle color and shadow
          Color circleColor;
          List<BoxShadow>? circleShadow;

          if (isCurrent) {
            circleColor = AppTheme.primaryColor;
            circleShadow = [
              BoxShadow(
                color: AppTheme.primaryColor.withOpacity(0.4),
                blurRadius: 4,
                spreadRadius: 2,
              )
            ];
          } else if (isCompleted) {
            circleColor = AppTheme.secondaryColor;
            circleShadow = null;
          } else {
            circleColor = const Color(0xFFCBD5E1);
            circleShadow = null;
          }

          // Determine line color
          // Line is green if this state and the next state are both completed
          Color lineColor = const Color(0xFFCBD5E1);
          if (!isLast) {
            final nextStatus = statesToShow[index + 1];
            if (isCompleted && isStateCompleted(nextStatus)) {
              lineColor = AppTheme.secondaryColor;
            }
          }

          String timeStr = '';
          String dateStr = '';
          if (isCompleted) {
            final dt = getFallbackTimestamp(status);
            timeStr = DateFormat('hh:mm a').format(dt);
            dateStr = DateFormat('dd/MM/yyyy').format(dt);
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: circleColor,
                      shape: BoxShape.circle,
                      boxShadow: circleShadow,
                    ),
                  ),
                  if (!isLast)
                    Container(
                      width: 2,
                      height: 32,
                      color: lineColor,
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 2,
                        children: [
                          Text(
                            status,
                            style: TextStyle(
                              fontWeight: isCurrent ? FontWeight.bold : (isCompleted ? FontWeight.w600 : FontWeight.normal),
                              fontSize: 12,
                              color: isCurrent
                                  ? AppTheme.textPrimaryColor
                                  : (isCompleted ? const Color(0xFF475569) : const Color(0xFF94A3B8)),
                            ),
                          ),
                          if (isCompleted)
                            Text(
                              '$timeStr, $dateStr',
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: Color(0xFF64748B),
                              ),
                            )
                          else
                            const Text(
                              'Pending',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: Color(0xFF94A3B8),
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildCancellationSection() {
    final cancelledByName = widget.appointment.overrideByName ?? 'Staff / Nurse';
    
    String cancelledAtStr = 'N/A';
    if (widget.appointment.overrideAt != null) {
      try {
        final dt = DateTime.parse(widget.appointment.overrideAt!).toLocal();
        cancelledAtStr = DateFormat('dd/MM/yyyy hh:mm a').format(dt);
      } catch (_) {}
    } else if (widget.appointment.updatedAt != null) {
      try {
        final dt = DateTime.parse(widget.appointment.updatedAt!).toLocal();
        cancelledAtStr = DateFormat('dd/MM/yyyy hh:mm a').format(dt);
      } catch (_) {}
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Cancellation Details',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Colors.red.shade900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildInfoItem('Cancelled By', cancelledByName, isCompact: true),
              ),
              Expanded(
                child: _buildInfoItem('Cancelled On', cancelledAtStr, isCompact: true),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Cancellation Reason',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Color(0xFF991B1B),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.red.shade100),
            ),
            child: Text(
              widget.appointment.cancellationReason?.isNotEmpty == true 
                  ? widget.appointment.cancellationReason!
                  : 'No cancellation reason logged.',
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF7F1D1D),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: child,
    );
  }

  Widget _buildInfoItem(String label, String value, {IconData? icon, Color? textColor, bool isCompact = false, Widget? customValueWidget}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isCompact ? 10 : 11,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF64748B),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: const Color(0xFF94A3B8)),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: customValueWidget ??
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: isCompact ? 12 : 13,
                      fontWeight: FontWeight.bold,
                      color: textColor ?? AppTheme.textPrimaryColor,
                    ),
                  ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildNurseReviewSection() {
    final suggestDateStr = DateFormat('yyyy-MM-dd').format(_suggestDate);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Requested Slot: ${widget.appointment.appointmentDate} at ${widget.appointment.appointmentTime}',
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _checkingAvailability ? null : _checkRequestedSlotAvailability,
                icon: const Icon(Icons.refresh, size: 14),
                label: const Text('Check Availability', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_checkingAvailability && _isSlotAvailable == null)
            const LinearProgressIndicator()
          else if (_isSlotAvailable != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _isSlotAvailable! ? Colors.green.shade50 : Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _isSlotAvailable! ? Colors.green.shade200 : Colors.red.shade200,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isSlotAvailable! ? 'Available' : 'Unavailable',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                      color: _isSlotAvailable! ? Colors.green.shade800 : Colors.red.shade800,
                    ),
                  ),
                  if (!_isSlotAvailable! && _availabilityReason.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      _availabilityReason,
                      style: TextStyle(fontSize: 12, color: Colors.red.shade700),
                    ),
                  ],
                ],
              ),
            ),
          if (_isSlotAvailable == true &&
              widget.appointment.status == 'Pending Nurse Review') ...[
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _submittingReview ? null : _confirmPendingAppointment,
              icon: const Icon(Icons.check_circle_outline, size: 16),
              label: const Text('Confirm'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade600,
                foregroundColor: Colors.white,
              ),
            ),
          ],
          if (_isSlotAvailable == false) ...[
            const SizedBox(height: 14),
            const Text(
              'Suggest Time Slot',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.indigo),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Date: $suggestDateStr',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton.icon(
                  onPressed: _checkingAvailability
                      ? null
                      : () async {
                          final now = DateTime.now();
                          final today = DateTime(now.year, now.month, now.day);
                          final lastDate = today.add(const Duration(days: 60));
                          final safeInitial = _suggestDate.isBefore(today)
                              ? today
                              : (_suggestDate.isAfter(lastDate)
                                  ? lastDate
                                  : _suggestDate);
                          final d = await showDatePicker(
                            context: context,
                            initialDate: safeInitial,
                            firstDate: today,
                            lastDate: lastDate,
                          );
                          if (d != null) {
                            setState(() => _suggestDate = d);
                            await _loadSlotsForSuggestDate(d);
                          }
                        },
                  icon: const Icon(Icons.calendar_today, size: 15),
                  label: const Text('Change Date'),
                ),
              ],
            ),
            if (_checkingAvailability)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: LinearProgressIndicator(),
              )
            else if (_availableSlotsForPickedDate.isEmpty)
              const Text(
                'No available slots on this date. Pick another date.',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              )
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _availableSlotsForPickedDate.map((slot) {
                  final selected = _selectedAlternatives.any(
                    (s) => s['date'] == suggestDateStr && s['time'] == slot,
                  );
                  return FilterChip(
                    label: Text(slot, style: const TextStyle(fontSize: 12)),
                    selected: selected,
                    onSelected: (val) {
                      setState(() {
                        if (val) {
                          _selectedAlternatives.add({'date': suggestDateStr, 'time': slot});
                        } else {
                          _selectedAlternatives.removeWhere(
                            (s) => s['date'] == suggestDateStr && s['time'] == slot,
                          );
                        }
                      });
                    },
                  );
                }).toList(),
              ),
            if (_selectedAlternatives.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _selectedAlternatives
                    .map(
                      (s) => Chip(
                        label: Text('${s['date']} ${s['time']}', style: const TextStyle(fontSize: 11)),
                        onDeleted: () => setState(() => _selectedAlternatives.remove(s)),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: _submittingReview ? null : _sendSuggestedAlternatives,
                icon: const Icon(Icons.schedule_send, size: 15),
                label: const Text('Send Suggested Time Slots'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo.shade600,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildActions() {
    final isMobile = MediaQuery.of(context).size.width < 768;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24, vertical: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (Provider.of<AuthProvider>(context, listen: false).user?.role.toLowerCase() != 'nurse' &&
              widget.appointment.id != null && widget.appointment.status != 'Cancelled') ...[
            ElevatedButton.icon(
              onPressed: () {
                BillingReceiptDialog.show(
                  context,
                  appointmentId: widget.appointment.id,
                  onPaymentSuccess: widget.onRefresh,
                );
              },
              icon: Icon(
                (widget.appointment.billingPaymentStatus == 'Paid' || widget.appointment.consultationFee == 0)
                    ? Icons.receipt_long
                    : Icons.payment,
                size: 16,
              ),
              label: Text(
                (widget.appointment.billingPaymentStatus == 'Paid' || widget.appointment.consultationFee == 0)
                    ? 'Receipt'
                    : 'Collect Fee',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: (widget.appointment.billingPaymentStatus == 'Paid' || widget.appointment.consultationFee == 0)
                    ? const Color(0xFF16A34A)
                    : const Color(0xFFD97706),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
            ),
            const SizedBox(width: 12),
          ],
          if (_isPendingRequest) ...[
            OutlinedButton.icon(
              onPressed: _submittingReview ? null : _cancelPendingRequest,
              icon: const Icon(Icons.cancel_outlined, size: 16, color: Colors.red),
              label: const Text('Cancel', style: TextStyle(color: Colors.red)),
            ),
            const SizedBox(width: 12),
          ],
          TextButton(
            onPressed: () => DiscardDialogHelper.handleCancelOrDismiss(context, isDirty: _isDirty),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
            ),
            child: const Text(
              'Close',
              style: TextStyle(color: Color(0xFF64748B), fontWeight: FontWeight.bold),
            ),
          ),
          if (_editingVitalsMode && !_isFutureAppointment) ...[
            const SizedBox(width: 12),
            ElevatedButton(
              onPressed: _isSaving ? null : _saveVitals,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F766E),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Text(
                      'Save Vitals',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}
