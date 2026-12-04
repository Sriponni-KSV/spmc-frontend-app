import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config/api_config.dart';
import '../services/api_service.dart';
import '../utils/app_theme.dart';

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
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: startDate,
                              firstDate: DateTime.now().subtract(const Duration(days: 7)),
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
                    decoration: InputDecoration(
                      labelText: 'Reason *',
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
    final isOnApprovedLeave = _approvedLeaveToday != null &&
        _approvedLeaveToday!['admin_override_punch'] != true;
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
                        Column(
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
                      ],
                    ),
                    // Punch Controls
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 220,
                          height: 44,
                          child: DropdownButtonFormField<String>(
                            initialValue: _selectedShift,
                            decoration: InputDecoration(
                              isDense: true,
                              labelText: 'Duty Shift',
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            items: _shifts
                                .map((s) => DropdownMenuItem(
                                      value: s,
                                      child: Text(_shiftTimingLabel(s), style: const TextStyle(fontSize: 12.5)),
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
                          onPressed: (_isActionLoading || !hasOpenPunch) ? null : _punchOut,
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
                            'You are on Approved Leave (${_approvedLeaveToday!['leave_type']}) today. Attendance punching is disabled unless authorised by Admin.',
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
                      _formatTimeDisplay(activeOrToday?['out_time']?.toString()),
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
  String? _shiftTiming;
  String? _nextShift;
  List<String> _workingDays = [];
  List<String> _weeklyOffDays = [];
  Map<String, dynamic>? _openRecord;
  Map<String, dynamic>? _approvedLeaveToday;
  Map<String, dynamic> _monthlySummary = {};
  List<Map<String, dynamic>> _todayRecords = [];
  List<Map<String, dynamic>> _monthlyRecords = [];
  List<Map<String, dynamic>> _leaveRequests = [];

  String get _baseUrl => ApiEndpoints.baseUrl;

  @override
  void initState() {
    super.initState();
    _loadStatus();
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
        _shiftTiming = emp['shift_timing']?.toString();
        _nextShift = emp['next_assigned_shift']?.toString();
        _openRecord = data['open_record'] != null
            ? Map<String, dynamic>.from(data['open_record'])
            : null;
        _approvedLeaveToday = data['approved_leave_today'] != null
            ? Map<String, dynamic>.from(data['approved_leave_today'])
            : null;
        _monthlySummary = Map<String, dynamic>.from(data['monthly_summary'] ?? {});
        _todayRecords = List<Map<String, dynamic>>.from(data['today_records'] ?? []);
        _monthlyRecords = List<Map<String, dynamic>>.from(data['monthly_records'] ?? []);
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
                            final picked = await showDatePicker(
                              context: ctx,
                              initialDate: startDate,
                              firstDate: DateTime.now().subtract(const Duration(days: 7)),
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
                    decoration: InputDecoration(
                      labelText: 'Reason *',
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

  void _openDoctorMonthlyHistoryDialog() {
    final presentDays = _monthlySummary['present_days'] ?? 0;
    final leaveDays = _monthlySummary['leave_days'] ?? 0;
    final totalMins = int.tryParse('${_monthlySummary['total_working_minutes'] ?? 0}') ?? 0;
    final totalHrs = '${totalMins ~/ 60}h ${totalMins % 60}m';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Monthly Attendance History', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: 560,
          height: 380,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  Chip(label: Text('Present: $presentDays', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF16A34A)))),
                  Chip(label: Text('Leave: $leaveDays', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFD97706)))),
                  Chip(label: Text('Worked: $totalHrs', style: const TextStyle(fontWeight: FontWeight.bold))),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: _monthlyRecords.isEmpty
                    ? const Center(child: Text('No attendance records for this month.'))
                    : SingleChildScrollView(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                            columns: const [
                              DataColumn(label: Text('Date', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('IN', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('OUT', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('Hours', style: TextStyle(fontWeight: FontWeight.bold))),
                              DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                            ],
                            rows: _monthlyRecords.map((r) {
                              final dt = DateTime.tryParse(r['attendance_date']?.toString() ?? '');
                              final mins = int.tryParse('${r['working_minutes'] ?? 0}') ?? 0;
                              final outVal = (r['in_time'] != null && r['out_time'] == null)
                                  ? '----'
                                  : (r['out_time']?.toString() ?? '--');
                              return DataRow(cells: [
                                DataCell(Text(dt != null ? DateFormat('dd MMM yyyy').format(dt) : '-')),
                                DataCell(Text('${r['in_time'] ?? '--'}')),
                                DataCell(Text(outVal)),
                                DataCell(Text('${mins ~/ 60}h ${mins % 60}m')),
                                DataCell(Text('${r['status'] ?? '-'}', style: const TextStyle(fontWeight: FontWeight.w600))),
                              ]);
                            }).toList(),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasOpenPunch = _openRecord != null;
    final hasCompletedCurrentShift = _todayRecords.any((r) =>
        r['shift_name'] == _assignedShift &&
        (r['out_time'] != null));
    final isOnApprovedLeave = _approvedLeaveToday != null &&
        _approvedLeaveToday!['admin_override_punch'] != true;
    final blockedByWeeklyOff = _isDoctor && _isWeeklyOff;

    final canPunchIn = !_loading && !_busy && !blockedByWeeklyOff && _hasAssignedShift && !hasOpenPunch && !hasCompletedCurrentShift && !isOnApprovedLeave;
    final canPunchOut = !_loading && !_busy && !blockedByWeeklyOff && hasOpenPunch;

    String statusLabel = 'Not Marked';
    if (blockedByWeeklyOff) {
      statusLabel = 'Not Available – Weekly Off';
    } else if (isOnApprovedLeave) {
      statusLabel = 'Leave';
    } else if (_openRecord != null) {
      final raw = _openRecord!['status']?.toString() ?? 'Present';
      statusLabel = (_isDoctor && raw == 'Present') ? 'Present – Out Pending' : raw;
    } else if (_todayRecords.isNotEmpty) {
      final rec = _todayRecords.first;
      final raw = rec['status']?.toString() ?? 'Present';
      if (_isDoctor && raw == 'Present') {
        statusLabel = rec['out_time'] == null ? 'Present – Out Pending' : 'Present – Completed';
      } else {
        statusLabel = raw;
      }
    }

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
            if (_isDoctor)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.primaryColor,
                  side: const BorderSide(color: AppTheme.primaryColor),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: _loading ? null : _openDoctorMonthlyHistoryDialog,
                icon: const Icon(Icons.calendar_month_outlined, size: 16),
                label: const Text('Monthly History', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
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
            Text(
              'Working Days: ${_workingDays.join(', ')} • Weekly Off: ${_weeklyOffDays.isEmpty ? 'None' : _weeklyOffDays.join(', ')} • Status: $statusLabel',
              textAlign: isCompact ? TextAlign.left : TextAlign.right,
              style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondaryColor, fontWeight: FontWeight.w600),
            ),
          ] else
            Text(
              !_isNurse
                  ? 'Duty Timing: 9:00 AM - 6:00 PM (General) • Status: $statusLabel'
                  : (!_hasAssignedShift
                      ? 'No Shift Assigned (Contact Admin) • Status: $statusLabel'
                      : 'Assigned Shift: $_assignedShift${_shiftTiming != null ? ' ($_shiftTiming)' : ''}${_nextShift != null ? ' • Next: $_nextShift' : ''} • Status: $statusLabel'),
              textAlign: isCompact ? TextAlign.left : TextAlign.right,
              style: TextStyle(
                fontSize: 11.5,
                color: (_isNurse && !_hasAssignedShift) ? AppTheme.dangerColor : AppTheme.textSecondaryColor,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ],
    );
  }
}

