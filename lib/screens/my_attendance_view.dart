import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config/api_config.dart';
import '../services/api_service.dart';
import '../utils/app_theme.dart';
import '../utils/attendance_export.dart';

class MyAttendanceView extends StatefulWidget {
  final bool isMobile;
  final bool embedded;

  const MyAttendanceView({super.key, this.isMobile = false, this.embedded = false});

  @override
  State<MyAttendanceView> createState() => _MyAttendanceViewState();
}

class _MyAttendanceViewState extends State<MyAttendanceView> {
  static const List<String> _shifts = ['Morning', 'Evening', 'Night', 'General'];
  static const List<String> _statuses = [
    'Present',
    'Leave',
  ];

  bool _isLoading = true;
  bool _isActionLoading = false;
  String? _error;

  Map<String, dynamic> _employee = {};
  Map<String, dynamic>? _openRecord;
  Map<String, dynamic>? _approvedLeaveToday;
  List<Map<String, dynamic>> _todayRecords = [];
  Map<String, dynamic> _monthlySummary = {};
  List<Map<String, dynamic>> _historyRecords = [];
  List<Map<String, dynamic>> _correctionRequests = [];
  List<Map<String, dynamic>> _leaveRequests = [];

  String _selectedShift = 'Morning';
  DateTime _selectedMonth = DateTime.now();
  int _activeTab = 0; // 0: Daily History, 1: Correction Requests, 2: Leave Requests

  late DateTime _now;
  Timer? _clockTimer;

  String get _baseUrl => ApiEndpoints.baseUrl;
  String get _isoMonth => DateFormat('yyyy-MM').format(_selectedMonth);

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _loadProfileAndHistory();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadProfileAndHistory() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final responses = await Future.wait([
        ApiService.get('$_baseUrl/attendance/me/profile'),
        ApiService.get('$_baseUrl/attendance/me/history?month=$_isoMonth'),
      ]);

      final profileBody = ApiService.decodeJsonResponse(responses[0]);
      final historyBody = ApiService.decodeJsonResponse(responses[1]);
      final profileData = Map<String, dynamic>.from(profileBody['data'] ?? {});
      final historyData = Map<String, dynamic>.from(historyBody['data'] ?? {});

      if (!mounted) return;
      final emp = Map<String, dynamic>.from(profileData['employee'] ?? {});
      final assignedShift = emp['assigned_shift']?.toString() ?? 'Morning';

      setState(() {
        _employee = emp;
        _selectedShift = _shifts.contains(assignedShift) ? assignedShift : 'Morning';
        _openRecord = profileData['open_record'] != null
            ? Map<String, dynamic>.from(profileData['open_record'])
            : null;
        _approvedLeaveToday = profileData['approved_leave_today'] != null
            ? Map<String, dynamic>.from(profileData['approved_leave_today'])
            : null;
        _todayRecords = List<Map<String, dynamic>>.from(profileData['today_records'] ?? []);
        _monthlySummary = Map<String, dynamic>.from(historyData['summary'] ?? profileData['monthly_summary'] ?? {});
        _historyRecords = List<Map<String, dynamic>>.from(historyData['records'] ?? []);
        _correctionRequests = List<Map<String, dynamic>>.from(historyData['correction_requests'] ?? []);
        _leaveRequests = List<Map<String, dynamic>>.from(profileData['leave_requests'] ?? []);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _loadHistoryOnly() async {
    try {
      final res = await ApiService.get('$_baseUrl/attendance/me/history?month=$_isoMonth');
      final body = ApiService.decodeJsonResponse(res);
      final data = Map<String, dynamic>.from(body['data'] ?? {});
      if (!mounted) return;
      setState(() {
        _monthlySummary = Map<String, dynamic>.from(data['summary'] ?? {});
        _historyRecords = List<Map<String, dynamic>>.from(data['records'] ?? []);
        _correctionRequests = List<Map<String, dynamic>>.from(data['correction_requests'] ?? []);
      });
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  Future<void> _punchIn() async {
    setState(() => _isActionLoading = true);
    try {
      final res = await ApiService.post('$_baseUrl/attendance/me/punch-in', {
        'shift_name': _selectedShift,
      });
      final body = ApiService.decodeJsonResponse(res);
      _showSnack(body['message']?.toString() ?? 'Marked IN successfully.');
      await _loadProfileAndHistory();
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  Future<void> _punchOut() async {
    setState(() => _isActionLoading = true);
    try {
      final res = await ApiService.post('$_baseUrl/attendance/me/punch-out', {});
      final body = ApiService.decodeJsonResponse(res);
      _showSnack(body['message']?.toString() ?? 'Marked OUT successfully.');
      await _loadProfileAndHistory();
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppTheme.dangerColor : const Color(0xFF16A34A),
      ),
    );
  }

  String _shiftTimingLabel(String shift) {
    switch (shift) {
      case 'Morning':
        return 'Morning (6:00 AM - 2:00 PM)';
      case 'Evening':
        return 'Evening (2:00 PM - 10:00 PM)';
      case 'Night':
        return 'Night (10:00 PM - 6:00 AM)';
      case 'General':
        return 'General (9:00 AM - 6:00 PM)';
      default:
        return shift;
    }
  }

  String _formatMinutes(dynamic minsVal) {
    final total = int.tryParse(minsVal?.toString() ?? '0') ?? 0;
    if (total <= 0) return '0h 00m';
    final h = total ~/ 60;
    final m = total % 60;
    return '${h}h ${m.toString().padLeft(2, '0')}m';
  }

  String _formatTimeDisplay(String? hhmm) {
    if (hhmm == null || hhmm.trim().isEmpty) return '--:--';
    final parts = hhmm.split(':');
    if (parts.length != 2) return hhmm;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    final dt = DateTime(2026, 1, 1, h, m);
    return DateFormat('hh:mm a').format(dt);
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Present':
      case 'Approved':
        return const Color(0xFF16A34A);
      case 'Leave':
      case 'Pending':
        return const Color(0xFFD97706);
      case 'Rejected':
        return const Color(0xFFDC2626);
      default:
        return AppTheme.textSecondaryColor;
    }
  }

  Future<void> _showApplyLeaveDialog() async {
    DateTime startDate = DateTime.now();
    DateTime endDate = DateTime.now();
    String leaveType = 'Casual Leave';
    final reasonCtrl = TextEditingController();
    String? reasonError;
    bool submitting = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.event_busy_outlined, color: AppTheme.primaryColor),
              SizedBox(width: 8),
              Text('Apply for Leave', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: leaveType,
                    decoration: InputDecoration(
                      labelText: 'Leave Type',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      isDense: true,
                    ),
                    items: ['Casual Leave', 'Sick Leave', 'Earned Leave', 'Emergency Leave']
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => leaveType = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final now = DateTime.now();
                            final today = DateTime(now.year, now.month, now.day);
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: startDate.isBefore(today) ? today : startDate,
                              firstDate: today,
                              lastDate: DateTime(2030),
                            );
                            if (picked != null) {
                              setDialogState(() {
                                startDate = picked;
                                if (endDate.isBefore(startDate)) endDate = startDate;
                              });
                            }
                          },
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: 'Start Date',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              isDense: true,
                            ),
                            child: Text(DateFormat('dd MMM yyyy').format(startDate)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: endDate,
                              firstDate: startDate,
                              lastDate: DateTime(2030),
                            );
                            if (picked != null) setDialogState(() => endDate = picked);
                          },
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: 'End Date',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              isDense: true,
                            ),
                            child: Text(DateFormat('dd MMM yyyy').format(endDate)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: reasonCtrl,
                    maxLines: 3,
                    onChanged: (val) {
                      final trimmed = val.trim();
                      String? nextErr;
                      if (trimmed.isNotEmpty && !RegExp(r'[A-Za-z]').hasMatch(trimmed)) {
                        nextErr = 'Please enter a valid leave reason containing text (not just numbers or symbols).';
                      }
                      if (nextErr != reasonError) {
                        setDialogState(() => reasonError = nextErr);
                      }
                    },
                    decoration: InputDecoration(
                      label: AppTheme.requiredLabel('Reason *'),
                      hintText: 'Enter reason for leave (e.g. Personal appointment)',
                      errorText: reasonError,
                      errorMaxLines: 2,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: AppTheme.primaryButton,
              onPressed: submitting
                  ? null
                  : () async {
                      if (reasonCtrl.text.trim().isEmpty) {
                        _showSnack('Please enter a leave reason.', isError: true);
                        return;
                      }
                      setDialogState(() => submitting = true);
                      try {
                        await ApiService.post('$_baseUrl/attendance/me/leave-request', {
                          'start_date': DateFormat('yyyy-MM-dd').format(startDate),
                          'end_date': DateFormat('yyyy-MM-dd').format(endDate),
                          'leave_type': leaveType,
                          'reason': reasonCtrl.text.trim(),
                        });
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        _showSnack('Leave request submitted for Admin approval.');
                        await _loadProfileAndHistory();
                      } catch (e) {
                        setDialogState(() => submitting = false);
                        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
                      }
                    },
              child: Text(submitting ? 'Submitting...' : 'Submit Leave'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCorrectionRequestDialog({Map<String, dynamic>? existingRecord}) async {
    DateTime reqDate = existingRecord != null
        ? (DateTime.tryParse(existingRecord['attendance_date']?.toString() ?? '') ?? DateTime.now())
        : DateTime.now();
    String reqShift = existingRecord?['shift_name']?.toString() ?? _selectedShift;
    if (!_shifts.contains(reqShift)) reqShift = 'Morning';
    String reqStatus = existingRecord?['status']?.toString() ?? 'Present';
    if (!_statuses.contains(reqStatus)) reqStatus = 'Present';

    final inCtrl = TextEditingController(text: existingRecord?['in_time']?.toString() ?? '06:00');
    final outCtrl = TextEditingController(text: existingRecord?['out_time']?.toString() ?? '14:00');
    final reasonCtrl = TextEditingController();
    String? reasonError;
    bool submitting = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final needsTime = reqStatus == 'Present';
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Row(
              children: [
                Icon(Icons.edit_calendar_outlined, color: AppTheme.primaryColor),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Request Attendance Correction',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 430,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTheme.borderColor),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.info_outline, size: 16, color: AppTheme.primaryColor),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Employees cannot directly edit saved records. Requests are sent to Admin for approval.',
                              style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondaryColor),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: existingRecord != null
                          ? null
                          : () async {
                              final picked = await showDatePicker(
                                context: ctx,
                                initialDate: reqDate,
                                firstDate: DateTime(2024),
                                lastDate: DateTime.now(),
                              );
                              if (picked != null) {
                                setDialogState(() => reqDate = picked);
                              }
                            },
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Attendance Date',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          isDense: true,
                          suffixIcon: const Icon(Icons.calendar_today, size: 16),
                        ),
                        child: Text(DateFormat('dd MMM yyyy').format(reqDate)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: reqShift,
                      decoration: InputDecoration(
                        labelText: 'Shift',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        isDense: true,
                      ),
                      items: _shifts
                          .map((s) => DropdownMenuItem(value: s, child: Text(_shiftTimingLabel(s), style: const TextStyle(fontSize: 13))))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setDialogState(() => reqShift = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: reqStatus,
                      decoration: InputDecoration(
                        labelText: 'Requested Status',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        isDense: true,
                      ),
                      items: _statuses
                          .map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontSize: 13))))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setDialogState(() => reqStatus = val);
                      },
                    ),
                    if (needsTime) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: inCtrl,
                              decoration: InputDecoration(
                                labelText: 'IN Time (HH:mm)',
                                hintText: '06:00',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: outCtrl,
                              decoration: InputDecoration(
                                labelText: 'OUT Time (HH:mm)',
                                hintText: '14:00',
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: reasonCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: 'Correction Reason * (e.g., Missed OUT punch)',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: submitting ? null : () => Navigator.pop(dialogCtx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: AppTheme.primaryButton,
                onPressed: submitting
                    ? null
                    : () async {
                        if (reasonCtrl.text.trim().isEmpty) {
                          _showSnack('Please enter a reason for the correction request.', isError: true);
                          return;
                        }
                        setDialogState(() => submitting = true);
                        try {
                          await ApiService.post('$_baseUrl/attendance/me/correction-request', {
                            if (existingRecord != null) 'attendance_id': existingRecord['id'],
                            'attendance_date': DateFormat('yyyy-MM-dd').format(reqDate),
                            'shift_name': reqShift,
                            'requested_status': reqStatus,
                            'requested_in_time': needsTime ? inCtrl.text.trim() : null,
                            'requested_out_time': needsTime ? outCtrl.text.trim() : null,
                            'reason': reasonCtrl.text.trim(),
                          });
                          if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                          _showSnack('Correction request submitted successfully.');
                          await _loadProfileAndHistory();
                        } catch (e) {
                          setDialogState(() => submitting = false);
                          _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
                        }
                      },
                child: Text(submitting ? 'Submitting...' : 'Submit Request'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: const TextStyle(color: AppTheme.dangerColor)),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: _loadProfileAndHistory, child: const Text('Retry')),
          ],
        ),
      );
    }

    final pad = widget.isMobile ? 16.0 : 24.0;
    final hasOpenPunch = _openRecord != null;
    final hasCompletedToday = _todayRecords.any((r) =>
        r['shift_name'] == _selectedShift &&
        (r['out_time'] != null));
    final bool isOnApprovedLeave = () {
      final leave = _approvedLeaveToday;
      if (leave == null) return false;
      if (leave['status'] != null && leave['status'].toString().trim() != 'Approved') {
        return false;
      }
      if (leave['admin_override_punch'] == true) return false;
      final lt = (leave['leave_type'] ?? '').toString().toLowerCase();
      return !RegExp(r'\b(half|partial)\b').hasMatch(lt);
    }();
    final todayPrimary = _todayRecords.isNotEmpty ? _todayRecords.first : null;
    final activeOrToday = _openRecord ?? todayPrimary;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 10,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.fingerprint_rounded, color: AppTheme.primaryColor, size: 24),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Attendance & Leave',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      DateFormat('EEEE, dd MMM yyyy • hh:mm:ss a').format(_now),
                      style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor),
                    ),
                  ],
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: _showApplyLeaveDialog,
                  icon: const Icon(Icons.event_busy_outlined, size: 17),
                  label: const Text('Apply Leave'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFD97706),
                    side: const BorderSide(color: Color(0xFFD97706)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _showCorrectionRequestDialog(),
                  icon: const Icon(Icons.edit_calendar_outlined, size: 17),
                  label: const Text('Request Correction'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primaryColor,
                    side: const BorderSide(color: AppTheme.primaryColor),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                IconButton(
                  onPressed: _loadProfileAndHistory,
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 18),

          // Employee Identity + Mark IN/OUT Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  runSpacing: 14,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.12),
                          child: Text(
                            (_employee['fullname']?.toString() ?? 'E').isNotEmpty
                                ? _employee['fullname'].toString()[0].toUpperCase()
                                : 'E',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _employee['fullname']?.toString() ?? 'Employee',
                                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 3),
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  _infoChip(Icons.badge_outlined, _employee['staff_unique_id']?.toString() ?? 'EMP'),
                                  _infoChip(Icons.work_outline, _employee['role_name']?.toString() ?? 'Staff'),
                                  _infoChip(Icons.apartment_outlined, _employee['department_name']?.toString() ?? 'General'),
                                  _infoChip(
                                    Icons.schedule_outlined,
                                    'Assigned: ${_employee['assigned_shift'] ?? _selectedShift}',
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    // Punch Controls
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 250,
                          height: 44,
                          child: DropdownButtonFormField<String>(
                            initialValue: _selectedShift,
                            isExpanded: true,
                            decoration: InputDecoration(
                              isDense: true,
                              labelText: 'Duty Shift',
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            items: _shifts
                                .map((s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(
                                        _shiftTimingLabel(s),
                                        style: const TextStyle(fontSize: 12.5),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ))
                                .toList(),
                            onChanged: hasOpenPunch
                                ? null
                                : (val) {
                                    if (val != null) setState(() => _selectedShift = val);
                                  },
                          ),
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF16A34A),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: (_isActionLoading || hasOpenPunch || hasCompletedToday || isOnApprovedLeave)
                              ? null
                              : _punchIn,
                          icon: const Icon(Icons.login_rounded, size: 18),
                          label: const Text('Punch IN', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFDC2626),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: (_isActionLoading || !hasOpenPunch || isOnApprovedLeave)
                              ? null
                              : _punchOut,
                          icon: const Icon(Icons.logout_rounded, size: 18),
                          label: const Text('Punch OUT', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                  ],
                ),
                if (isOnApprovedLeave) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFCD34D)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.event_busy_rounded, size: 18, color: Color(0xFFD97706)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'You have approved leave for today (${_approvedLeaveToday!['leave_type']}). Punch In is not permitted.',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF92400E)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                const Divider(height: 1, color: AppTheme.borderColor),
                const SizedBox(height: 14),
                // Today's Status Bar
                Wrap(
                  spacing: 16,
                  runSpacing: 10,
                  children: [
                    _statusTile(
                      'Today\'s Status',
                      activeOrToday != null
                          ? (hasOpenPunch ? 'On Duty (Punched IN)' : activeOrToday['status']?.toString() ?? 'Marked')
                          : 'Not Marked',
                      activeOrToday != null ? _statusColor(activeOrToday['status']?.toString() ?? 'Present') : AppTheme.textSecondaryColor,
                    ),
                    _statusTile(
                      'Active Shift',
                      activeOrToday?['shift_name']?.toString() ?? _selectedShift,
                      AppTheme.primaryColor,
                    ),
                    _statusTile(
                      'IN Time',
                      _formatTimeDisplay(activeOrToday?['in_time']?.toString()),
                      const Color(0xFF16A34A),
                    ),
                    _statusTile(
                      'OUT Time',
                      (activeOrToday != null &&
                              activeOrToday['in_time'] != null &&
                              activeOrToday['out_time'] == null)
                          ? 'OUT PENDING'
                          : _formatTimeDisplay(activeOrToday?['out_time']?.toString()),
                      const Color(0xFFDC2626),
                    ),
                    _statusTile(
                      'Total Working Hours',
                      _formatMinutes(activeOrToday?['working_minutes']),
                      const Color(0xFF0284C7),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Monthly Summary KPIs
          LayoutBuilder(
            builder: (ctx, box) {
              final cols = box.maxWidth >= 900 ? 4 : 2;
              final itemW = (box.maxWidth - (cols - 1) * 12) / cols;
              final kpis = [
                ('Present', '${_monthlySummary['present_days'] ?? 0}', const Color(0xFF16A34A)),
                ('Leave', '${_monthlySummary['leave_days'] ?? 0}', const Color(0xFFD97706)),
                ('Total Hours', _formatMinutes(_monthlySummary['total_working_minutes']), AppTheme.primaryColor),
                ('Overtime', _formatMinutes(_monthlySummary['total_overtime_minutes']), const Color(0xFF7C3AED)),
              ];
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: kpis
                    .map((k) => SizedBox(
                          width: itemW,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.borderColor),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(k.$2, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: k.$3)),
                                const SizedBox(height: 2),
                                Text(k.$1, style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondaryColor, fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                        ))
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 18),

          // Sub-tabs & Month Selector
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _tabPill(0, 'Daily & Monthly History (${_historyRecords.length})'),
                      const SizedBox(width: 4),
                      _tabPill(1, 'Correction Requests (${_correctionRequests.length})'),
                      const SizedBox(width: 4),
                      _tabPill(2, 'Leave Requests (${_leaveRequests.length})'),
                    ],
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _selectedMonth,
                    firstDate: DateTime(2024),
                    lastDate: DateTime(2030),
                  );
                  if (picked != null) {
                    setState(() => _selectedMonth = picked);
                    await _loadHistoryOnly();
                  }
                },
                icon: const Icon(Icons.calendar_month_outlined, size: 16),
                label: Text('Month: ${DateFormat('MMM yyyy').format(_selectedMonth)}'),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (_activeTab == 0)
            _buildHistoryTable()
          else if (_activeTab == 1)
            _buildCorrectionRequestsList()
          else
            _buildLeaveRequestsList(),
        ],
      );

    if (widget.embedded) {
      return content;
    }
    return SingleChildScrollView(
      padding: EdgeInsets.all(pad),
      child: content,
    );
  }

  Widget _infoChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppTheme.textSecondaryColor),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
        ],
      ),
    );
  }

  Widget _statusTile(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: AppTheme.textSecondaryColor)),
          const SizedBox(height: 3),
          Text(value, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  Widget _tabPill(int idx, String label) {
    final selected = _activeTab == idx;
    return InkWell(
      onTap: () => setState(() => _activeTab = idx),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
            color: selected ? AppTheme.primaryColor : AppTheme.textSecondaryColor,
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryTable() {
    if (_historyRecords.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: const Center(child: Text('No attendance records found for this month.')),
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
          columns: const [
            DataColumn(label: Text('Date', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Shift', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('IN Time', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('OUT Time', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Working Hours', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Overtime', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
            DataColumn(label: Text('Action', style: TextStyle(fontWeight: FontWeight.bold))),
          ],
          rows: _historyRecords.map((r) {
            final dt = DateTime.tryParse(r['attendance_date']?.toString() ?? '');
            final status = r['status']?.toString() ?? '-';
            final col = _statusColor(status);
            return DataRow(
              cells: [
                DataCell(Text(dt != null ? DateFormat('dd MMM yyyy').format(dt) : '-')),
                DataCell(Text(r['shift_name']?.toString() ?? '-')),
                DataCell(Text(_formatTimeDisplay(r['in_time']?.toString()))),
                DataCell(Text(_formatTimeDisplay(r['out_time']?.toString()))),
                DataCell(Text(_formatMinutes(r['working_minutes']), style: const TextStyle(fontWeight: FontWeight.w600))),
                DataCell(Text(_formatMinutes(r['overtime_minutes']))),
                DataCell(
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: col.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(status, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: col)),
                  ),
                ),
                DataCell(
                  TextButton.icon(
                    onPressed: () => _showCorrectionRequestDialog(existingRecord: r),
                    icon: const Icon(Icons.edit_note_rounded, size: 16),
                    label: const Text('Request Fix', style: TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildCorrectionRequestsList() {
    if (_correctionRequests.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: const Center(child: Text('You have not submitted any correction requests.')),
      );
    }

    return Column(
      children: _correctionRequests.map((cr) {
        final dt = DateTime.tryParse(cr['attendance_date']?.toString() ?? '');
        final st = cr['status']?.toString() ?? 'Pending';
        final col = _statusColor(st);
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${dt != null ? DateFormat('dd MMM yyyy').format(dt) : '-'} • ${cr['shift_name'] ?? ''} Shift',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: col.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(st, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: col)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Requested: ${cr['requested_status']} (${_formatTimeDisplay(cr['requested_in_time']?.toString())} - ${_formatTimeDisplay(cr['requested_out_time']?.toString())})',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text('Reason: ${cr['reason'] ?? '-'}', style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor)),
              if (cr['admin_remarks'] != null && cr['admin_remarks'].toString().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Admin Remarks (${cr['reviewed_by_name'] ?? 'Admin'}): ${cr['admin_remarks']}',
                  style: const TextStyle(fontSize: 12, color: AppTheme.primaryColor, fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildLeaveRequestsList() {
    if (_leaveRequests.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: const Center(child: Text('You have not submitted any leave requests.')),
      );
    }

    return Column(
      children: _leaveRequests.map((lr) {
        final sDt = DateTime.tryParse(lr['start_date']?.toString() ?? '');
        final eDt = DateTime.tryParse(lr['end_date']?.toString() ?? '');
        final st = lr['status']?.toString() ?? 'Pending';
        final col = _statusColor(st);
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${lr['leave_type'] ?? 'Leave'} • ${sDt != null ? DateFormat('dd MMM yyyy').format(sDt) : '-'} to ${eDt != null ? DateFormat('dd MMM yyyy').format(eDt) : '-'}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: col.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(st, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: col)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text('Reason: ${lr['reason'] ?? '-'}', style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor)),
              if (lr['admin_remarks'] != null && lr['admin_remarks'].toString().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  'Admin Remarks: ${lr['admin_remarks']}',
                  style: const TextStyle(fontSize: 12, color: AppTheme.primaryColor, fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),
        );
      }).toList(),
    );
  }
}

class ProfilePunchActionsBar extends StatefulWidget {
  const ProfilePunchActionsBar({super.key});

  @override
  State<ProfilePunchActionsBar> createState() => _ProfilePunchActionsBarState();
}

class _ProfilePunchActionsBarState extends State<ProfilePunchActionsBar> {
  bool _loading = true;
  bool _busy = false;
  bool _isNurse = false;
  bool _isDoctor = false;
  bool _isWeeklyOff = false;
  bool _hasSpecialDuty = false;
  bool _hasAssignedShift = false;
  String? _assignedShift;
  String? _assignedShiftLabel;
  String? _shiftStartTime;
  String? _shiftEndTime;
  String? _shiftDate;
  String? _shiftTiming;
  String? _nextShift;
  Timer? _autoRefreshTimer;
  List<String> _workingDays = [];
  List<String> _weeklyOffDays = [];
  Map<String, dynamic>? _openRecord;
  Map<String, dynamic>? _approvedLeaveToday;
  List<Map<String, dynamic>> _todayRecords = [];
  List<Map<String, dynamic>> _leaveRequests = [];

  String get _baseUrl => ApiEndpoints.baseUrl;

  @override
  void initState() {
    super.initState();
    _loadStatus();
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && !_busy) _loadStatus();
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    super.dispose();
  }

  String _fmt12h(String? hhmm) {
    if (hhmm == null || hhmm.trim().isEmpty) return '--';
    final parts = hhmm.trim().split(':');
    if (parts.length != 2) return hhmm;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    return DateFormat('hh:mm a').format(DateTime(2026, 1, 1, h, m));
  }

  String _fmtRecordTime(Map<String, dynamic>? rec, String tsKey, String timeKey) {
    if (rec == null) return '--';
    final rawTime = rec[timeKey]?.toString().trim();
    if (rawTime != null && rawTime.isNotEmpty) {
      return _fmt12h(rawTime);
    }
    final rawTs = rec[tsKey]?.toString().trim();
    if (rawTs != null && rawTs.isNotEmpty) {
      final parsed = DateTime.tryParse(rawTs);
      if (parsed != null) {
        return DateFormat('hh:mm a').format(parsed.toLocal());
      }
    }
    return '--';
  }

  Future<void> _loadStatus() async {
    try {
      final res = await ApiService.get('$_baseUrl/attendance/me/profile');
      final body = ApiService.decodeJsonResponse(res);
      final data = Map<String, dynamic>.from(body['data'] ?? {});
      final emp = Map<String, dynamic>.from(data['employee'] ?? {});
      if (!mounted) return;
      setState(() {
        _isNurse = emp['is_nurse'] == true;
        _isDoctor = emp['is_doctor'] == true;
        _isWeeklyOff = emp['is_weekly_off'] == true;
        _hasSpecialDuty = emp['has_special_duty'] == true;
        _workingDays = List<String>.from(emp['working_days'] ?? []);
        _weeklyOffDays = List<String>.from(emp['weekly_off_days'] ?? []);
        _hasAssignedShift = emp['has_assigned_shift'] == true;
        _assignedShift = emp['current_shift']?.toString() ??
            emp['assigned_shift']?.toString();
        _assignedShiftLabel = emp['assigned_shift_label']?.toString();
        _shiftStartTime = emp['shift_start_time']?.toString();
        _shiftEndTime = emp['shift_end_time']?.toString();
        _shiftDate = emp['shift_date']?.toString() ?? data['server_date']?.toString();
        _shiftTiming = emp['shift_timing']?.toString();
        _nextShift = emp['next_assigned_shift']?.toString();
        _openRecord = data['open_record'] != null
            ? Map<String, dynamic>.from(data['open_record'])
            : null;
        _approvedLeaveToday = data['approved_leave_today'] != null
            ? Map<String, dynamic>.from(data['approved_leave_today'])
            : null;
        _todayRecords = List<Map<String, dynamic>>.from(data['today_records'] ?? []);
        _leaveRequests = List<Map<String, dynamic>>.from(data['leave_requests'] ?? []);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppTheme.dangerColor : const Color(0xFF16A34A),
      ),
    );
  }

  Future<void> _punchIn() async {
    setState(() => _busy = true);
    try {
      final res = await ApiService.post('$_baseUrl/attendance/me/punch-in', {});
      final body = ApiService.decodeJsonResponse(res);
      _showSnack(body['message']?.toString() ?? 'Punched IN successfully.');
      await _loadStatus();
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _punchOut() async {
    setState(() => _busy = true);
    try {
      final res = await ApiService.post('$_baseUrl/attendance/me/punch-out', {});
      final body = ApiService.decodeJsonResponse(res);
      _showSnack(body['message']?.toString() ?? 'Punched OUT successfully.');
      await _loadStatus();
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openApplyLeaveDialog() async {
    DateTime startDate = DateTime.now();
    DateTime endDate = DateTime.now();
    String leaveType = 'Casual Leave';
    final reasonCtrl = TextEditingController();
    String? reasonError;
    bool submitting = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.event_busy_outlined, color: AppTheme.primaryColor),
              SizedBox(width: 8),
              Text('Apply Leave', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: leaveType,
                    decoration: InputDecoration(
                      labelText: 'Leave Type',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      isDense: true,
                    ),
                    items: ['Casual Leave', 'Sick Leave', 'Earned Leave', 'Emergency Leave']
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => leaveType = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final now = DateTime.now();
                            final today = DateTime(now.year, now.month, now.day);
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: startDate.isBefore(today) ? today : startDate,
                              firstDate: today,
                              lastDate: DateTime(2030),
                            );
                            if (picked != null) {
                              setDialogState(() {
                                startDate = picked;
                                if (endDate.isBefore(startDate)) endDate = startDate;
                              });
                            }
                          },
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: 'Start Date',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              isDense: true,
                            ),
                            child: Text(DateFormat('dd MMM yyyy').format(startDate)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: endDate,
                              firstDate: startDate,
                              lastDate: DateTime(2030),
                            );
                            if (picked != null) setDialogState(() => endDate = picked);
                          },
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: 'End Date',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              isDense: true,
                            ),
                            child: Text(DateFormat('dd MMM yyyy').format(endDate)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: reasonCtrl,
                    maxLines: 3,
                    onChanged: (val) {
                      final trimmed = val.trim();
                      String? nextErr;
                      if (trimmed.isNotEmpty && !RegExp(r'[A-Za-z]').hasMatch(trimmed)) {
                        nextErr = 'Please enter a valid leave reason containing text (not just numbers or symbols).';
                      }
                      if (nextErr != reasonError) {
                        setDialogState(() => reasonError = nextErr);
                      }
                    },
                    decoration: InputDecoration(
                      label: AppTheme.requiredLabel('Reason *'),
                      hintText: 'Enter reason for leave (e.g. Personal appointment)',
                      errorText: reasonError,
                      errorMaxLines: 2,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  if (_leaveRequests.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text(
                      'Recent Leave Requests',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    ..._leaveRequests.take(3).map((lr) {
                      final st = lr['status']?.toString() ?? 'Pending';
                      final col = st == 'Approved'
                          ? const Color(0xFF16A34A)
                          : (st == 'Rejected' ? const Color(0xFFDC2626) : const Color(0xFFD97706));
                      final sDt = DateTime.tryParse(lr['start_date']?.toString() ?? '');
                      final eDt = DateTime.tryParse(lr['end_date']?.toString() ?? '');
                      return Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppTheme.borderColor),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${lr['leave_type']} (${sDt != null ? DateFormat('dd MMM').format(sDt) : '-'} - ${eDt != null ? DateFormat('dd MMM').format(eDt) : '-'})',
                                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: col.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(st, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: col)),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: AppTheme.primaryButton,
              onPressed: submitting
                  ? null
                  : () async {
                      final trimmedReason = reasonCtrl.text.trim();
                      if (trimmedReason.isEmpty) {
                        setDialogState(() => reasonError = 'Please enter a leave reason.');
                        return;
                      }
                      if (!RegExp(r'[A-Za-z]').hasMatch(trimmedReason)) {
                        setDialogState(() {
                          reasonError = 'Please enter a valid leave reason containing text (not just numbers or symbols).';
                        });
                        return;
                      }
                      setDialogState(() {
                        reasonError = null;
                        submitting = true;
                      });
                      try {
                        final res = await ApiService.post('$_baseUrl/attendance/me/leave-request', {
                          'start_date': DateFormat('yyyy-MM-dd').format(startDate),
                          'end_date': DateFormat('yyyy-MM-dd').format(endDate),
                          'leave_type': leaveType,
                          'reason': trimmedReason,
                        });
                        final body = ApiService.decodeJsonResponse(res);
                        if (res.statusCode < 200 || res.statusCode >= 300 || body['success'] != true) {
                          throw Exception(body['message']?.toString() ?? 'Failed to submit leave request.');
                        }
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        _showSnack('Leave request submitted for Admin approval.');
                        await _loadStatus();
                      } catch (e) {
                        setDialogState(() => submitting = false);
                        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
                      }
                    },
              child: Text(submitting ? 'Submitting...' : 'Submit Leave'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openMySalarySlipsDialog() async {
    setState(() => _busy = true);
    List<Map<String, dynamic>> slips = [];
    try {
      final res = await ApiService.get('$_baseUrl/payroll/me/slips');
      final body = ApiService.decodeJsonResponse(res);
      slips = List<Map<String, dynamic>>.from(body['data'] ?? []);
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
      return;
    }
    if (mounted) setState(() => _busy = false);
    if (!mounted) return;

    String fmtCurr(dynamic v) {
      final n = double.tryParse('${v ?? 0}') ?? 0;
      return '₹${n.toStringAsFixed(2)}';
    }

    String fmtOtHrs(dynamic mins) {
      final m = int.tryParse('${mins ?? 0}') ?? 0;
      return '${(m / 60).toStringAsFixed(2)} hrs';
    }

    Widget slipRow(String label, String val, {bool bold = false, Color? color}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: Text(label, style: TextStyle(fontSize: 12.5, fontWeight: bold ? FontWeight.bold : FontWeight.w500))),
            Text(val, style: TextStyle(fontSize: 12.5, fontWeight: bold ? FontWeight.bold : FontWeight.w600, color: color)),
          ],
        ),
      );
    }

    void showSingleSlip(Map<String, dynamic> rec) {
      final rawMonth = rec['payroll_month']?.toString() ?? '';
      final parsedMonth = DateTime.tryParse('$rawMonth-01');
      final monthLabel = parsedMonth != null ? DateFormat('MMMM yyyy').format(parsedMonth) : rawMonth;
      final hospitalName = rec['hospital_name']?.toString() ?? 'Sri Ponni Medical Centre';
      final payStatus = rec['payment_status']?.toString() ?? 'Pending';
      final rawPayDate = rec['payment_date']?.toString();
      final payDateStr = (rawPayDate != null && DateTime.tryParse(rawPayDate) != null)
          ? DateFormat('dd MMM yyyy').format(DateTime.parse(rawPayDate))
          : '--';
      final presentDays = '${rec['present_days'] ?? 0}';
      final paidLeave = '${rec['paid_leave_days'] ?? 0} days';
      final unpaidLeave = '${rec['unpaid_leave_days'] ?? 0} days';
      final otHours = fmtOtHrs(rec['approved_ot_minutes']);

      Future<void> triggerPrintOrPdf({bool downloadOnly = false}) async {
        Uint8List? serverPdfBytes;
        if (downloadOnly && rec['id'] != null) {
          try {
            final pdfRes = await ApiService.get('$_baseUrl/payroll/me/slips/${rec['id']}/pdf');
            final contentType = (pdfRes.headers['content-type'] ?? '').toLowerCase();
            if (pdfRes.statusCode == 200 &&
                contentType.contains('application/pdf') &&
                pdfRes.bodyBytes.isNotEmpty) {
              serverPdfBytes = pdfRes.bodyBytes;
            } else if (pdfRes.statusCode == 403) {
              final errBody = ApiService.decodeJsonResponse(pdfRes);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(errBody['message']?.toString() ?? 'Unauthorized to download this salary slip.'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
              return;
            }
          } catch (_) {
            // Fall back to client-side PDF generation if backend PDF stream is unreachable or 404
          }
        }
        if (!context.mounted) return;
        await printSalarySlipPdf(
          context: context,
          hospitalName: hospitalName,
          employeeName: '${rec['employee_name'] ?? ''}',
          employeeId: '${rec['employee_unique_id'] ?? ''}',
          department: '${rec['department_name'] ?? 'General'}',
          designation: '${rec['role_name'] ?? 'Staff'}',
          salaryMonth: monthLabel,
          presentDays: presentDays,
          paidLeave: paidLeave,
          unpaidLeave: unpaidLeave,
          approvedOtHours: otHours,
          monthlySalary: fmtCurr(rec['basic_salary']),
          otAmount: '+ ${fmtCurr(rec['ot_amount'])}',
          employeePf: '- ${fmtCurr(rec['pf_deduction'])}',
          leaveDeduction: '- ${fmtCurr(rec['leave_deduction'])}',
          netSalary: fmtCurr(rec['net_salary']),
          paymentDate: payDateStr,
          paymentStatus: payStatus,
          payrollStatus: '${rec['status'] ?? 'Finalized'}',
          downloadOnly: downloadOnly,
          prebuiltPdfBytes: serverPdfBytes,
        );
      }

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.receipt_long_outlined, color: AppTheme.primaryColor),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(hospitalName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.primaryColor)),
                    Text('Monthly Salary Slip — $monthLabel', style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor)),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Employee Details', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primaryColor)),
                  const SizedBox(height: 4),
                  slipRow('Employee Name', '${rec['employee_name'] ?? ''}'),
                  slipRow('Employee ID', '${rec['employee_unique_id'] ?? ''}'),
                  slipRow('Department', '${rec['department_name'] ?? 'General'}'),
                  slipRow('Designation', '${rec['role_name'] ?? 'Staff'}'),
                  slipRow('Salary Month', monthLabel),
                  const Divider(height: 18),
                  const Text('Attendance Details', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primaryColor)),
                  const SizedBox(height: 4),
                  slipRow('Present Days', presentDays),
                  slipRow('Paid Leave', paidLeave),
                  slipRow('Unpaid Leave', unpaidLeave),
                  slipRow('Approved OT Hours', otHours),
                  const Divider(height: 18),
                  const Text('Salary Details — Earnings', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF16A34A))),
                  const SizedBox(height: 4),
                  slipRow('Fixed Monthly Salary', fmtCurr(rec['basic_salary']), bold: true),
                  slipRow('Approved OT Amount', '+ ${fmtCurr(rec['ot_amount'])}', color: const Color(0xFF16A34A)),
                  const SizedBox(height: 8),
                  const Text('Salary Details — Deductions', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFDC2626))),
                  const SizedBox(height: 4),
                  slipRow('Employee PF (${rec['pf_percent']}%)', '- ${fmtCurr(rec['pf_deduction'])}', color: const Color(0xFFDC2626)),
                  slipRow('Unpaid Leave Deduction', '- ${fmtCurr(rec['leave_deduction'])}', color: const Color(0xFFDC2626)),
                  const Divider(height: 18),
                  slipRow('Net Salary Payable', fmtCurr(rec['net_salary']), bold: true, color: AppTheme.primaryColor),
                  const Divider(height: 18),
                  const Text('Payment Details', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primaryColor)),
                  const SizedBox(height: 4),
                  slipRow('Payroll Status', '${rec['status'] ?? 'Finalized'}', color: const Color(0xFF16A34A), bold: true),
                  slipRow('Payment Status', payStatus, color: payStatus == 'Paid' ? const Color(0xFF16A34A) : const Color(0xFFD97706), bold: true),
                  slipRow('Payment Date', payDateStr),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
            OutlinedButton.icon(
              onPressed: () => triggerPrintOrPdf(downloadOnly: false),
              icon: const Icon(Icons.print_outlined, size: 16),
              label: const Text('Print'),
            ),
            ElevatedButton.icon(
              style: AppTheme.primaryButton,
              onPressed: () => triggerPrintOrPdf(downloadOnly: true),
              icon: const Icon(Icons.download_outlined, size: 16),
              label: const Text('Download PDF'),
            ),
          ],
        ),
      );
    }

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('My Salary Slips (Finalized)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: 480,
          height: 320,
          child: slips.isEmpty
              ? const Center(
                  child: Text(
                    'No finalized salary slips available yet.\nSalary slips appear once Admin finalizes monthly payroll.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.textSecondaryColor),
                  ),
                )
              : ListView.separated(
                  itemCount: slips.length,
                  separatorBuilder: (_, __) => const Divider(height: 12),
                  itemBuilder: (_, i) {
                    final s = slips[i];
                    final m = s['payroll_month']?.toString() ?? '';
                    final dt = DateTime.tryParse('$m-01');
                    final label = dt != null ? DateFormat('MMMM yyyy').format(dt) : m;
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      title: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                      subtitle: Text(
                        'Net Payable: ${fmtCurr(s['net_salary'])} • Payment: ${s['payment_status'] ?? 'Pending'}',
                        style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                      ),
                      trailing: ElevatedButton.icon(
                        style: AppTheme.primaryButton,
                        onPressed: () => showSingleSlip(s),
                        icon: const Icon(Icons.visibility_outlined, size: 15),
                        label: const Text('View'),
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  bool _isBlockingApprovedLeave(Map<String, dynamic>? leave) {
    if (leave == null) return false;
    if (leave['status'] != null &&
        leave['status'].toString().trim() != 'Approved') {
      return false;
    }
    if (leave['admin_override_punch'] == true) return false;
    final lt = (leave['leave_type'] ?? '').toString().toLowerCase();
    if (RegExp(r'\b(half|partial)\b').hasMatch(lt)) return false;
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final hasOpenPunch = _openRecord != null;
    final hasCompletedCurrentShift = _todayRecords.any((r) =>
        r['shift_name'] == _assignedShift &&
        (r['out_time'] != null));
    final isOnApprovedLeave = _isBlockingApprovedLeave(_approvedLeaveToday);
    final blockedByWeeklyOff = _isDoctor && _isWeeklyOff;

    final canPunchIn = !_loading && !_busy && !blockedByWeeklyOff && _hasAssignedShift && !hasOpenPunch && !hasCompletedCurrentShift && !isOnApprovedLeave;
    final canPunchOut = !_loading && !_busy && !blockedByWeeklyOff && hasOpenPunch && !isOnApprovedLeave;

    String statusLabel = 'Not Marked';
    if (blockedByWeeklyOff) {
      statusLabel = 'Not Available – Weekly Off';
    } else if (_isNurse && !_hasAssignedShift) {
      statusLabel = 'No Shift Assigned';
    } else if (isOnApprovedLeave) {
      statusLabel = 'Leave';
    } else if (_openRecord != null) {
      final raw = _openRecord!['status']?.toString() ?? 'Present';
      statusLabel = (_isDoctor && raw == 'Present')
          ? 'Present – Out Pending'
          : (raw == 'Present' ? 'Present (OUT Pending)' : raw);
    } else if (_todayRecords.isNotEmpty) {
      final rec = _todayRecords.firstWhere(
        (r) => r['shift_name'] == _assignedShift,
        orElse: () => _todayRecords.first,
      );
      final raw = rec['status']?.toString() ?? 'Present';
      if (raw == 'Present') {
        statusLabel = rec['out_time'] == null
            ? (_isDoctor ? 'Present – Out Pending' : 'Present (OUT Pending)')
            : 'Present – Completed';
      } else {
        statusLabel = raw;
      }
    }

    Map<String, dynamic>? activeNurseRec = _openRecord;
    if (activeNurseRec == null && _todayRecords.isNotEmpty) {
      activeNurseRec = _todayRecords.firstWhere(
        (r) => r['shift_name'] == _assignedShift,
        orElse: () => _todayRecords.first,
      );
    }
    final actualInStr = activeNurseRec != null ? _fmtRecordTime(activeNurseRec, 'in_timestamp', 'in_time') : '--';
    final bool isOutPending = activeNurseRec != null &&
        activeNurseRec['in_time'] != null &&
        activeNurseRec['out_time'] == null;
    final actualOutStr = activeNurseRec == null
        ? '--'
        : (isOutPending ? 'OUT PENDING' : _fmtRecordTime(activeNurseRec, 'out_timestamp', 'out_time'));
    final shiftDateFormatted = _shiftDate != null && DateTime.tryParse(_shiftDate!) != null
        ? DateFormat('dd MMM yyyy').format(DateTime.parse(_shiftDate!))
        : '--';

    final isCompact = MediaQuery.sizeOf(context).width < 750;
    return Column(
      crossAxisAlignment: isCompact ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: isCompact ? WrapAlignment.start : WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF16A34A),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: canPunchIn ? _punchIn : null,
              icon: const Icon(Icons.login_rounded, size: 16),
              label: const Text('Punch In', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: canPunchOut ? _punchOut : null,
              icon: const Icon(Icons.logout_rounded, size: 16),
              label: const Text('Punch Out', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFD97706),
                side: const BorderSide(color: Color(0xFFD97706)),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: (_loading || _busy) ? null : _openApplyLeaveDialog,
              icon: const Icon(Icons.event_busy_outlined, size: 16),
              label: const Text('Apply Leave', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.primaryColor,
                side: const BorderSide(color: AppTheme.primaryColor),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: (_loading || _busy) ? null : _openMySalarySlipsDialog,
              icon: const Icon(Icons.receipt_long_outlined, size: 16),
              label: const Text('Salary Slips', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        if (!_loading) ...[
          const SizedBox(height: 6),
          if (_isDoctor) ...[
            if (blockedByWeeklyOff)
              Container(
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF7C3AED).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Not Available – Weekly Off',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Color(0xFF7C3AED)),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                'Working Days: ${_workingDays.join(', ')} • Weekly Off: ${_weeklyOffDays.isEmpty ? 'None' : _weeklyOffDays.join(', ')}',
                textAlign: isCompact ? TextAlign.left : TextAlign.right,
                style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondaryColor, fontWeight: FontWeight.w600),
              ),
            ),
          ],
          if (isOnApprovedLeave)
            Container(
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: const Text(
                'You have approved leave for today. Punch In is not permitted.',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFB45309),
                ),
              ),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: (_isNurse && !_hasAssignedShift) ? const Color(0xFFFEF2F2) : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: (_isNurse && !_hasAssignedShift) ? const Color(0xFFFCA5A5) : AppTheme.borderColor,
              ),
            ),
            child: Column(
              crossAxisAlignment: isCompact ? CrossAxisAlignment.start : CrossAxisAlignment.end,
              children: [
                Text(
                  (_isNurse && !_hasAssignedShift)
                      ? 'No Shift Assigned (Contact Admin)'
                      : 'Assigned Shift: ${_assignedShiftLabel ?? _assignedShift ?? 'General'} • Date: $shiftDateFormatted',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: (_isNurse && !_hasAssignedShift) ? AppTheme.dangerColor : AppTheme.primaryColor,
                  ),
                ),
                if (!(_isNurse && !_hasAssignedShift)) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Start: ${_fmt12h(_shiftStartTime)} • End: ${_fmt12h(_shiftEndTime)}${_nextShift != null ? ' • Next Shift: $_nextShift' : ''}',
                    style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondaryColor, fontWeight: FontWeight.w600),
                  ),
                ],
                const SizedBox(height: 3),
                Text(
                  'Punch In: $actualInStr • Punch Out: $actualOutStr • Status: $statusLabel',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: isOutPending ? const Color(0xFFD97706) : AppTheme.textPrimaryColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

