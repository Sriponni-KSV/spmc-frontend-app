import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config/api_config.dart';
import '../services/api_service.dart';
import '../utils/app_theme.dart';
import '../utils/attendance_export.dart';

class AttendanceManagementView extends StatefulWidget {
  final bool isMobile;

  const AttendanceManagementView({super.key, this.isMobile = false});

  @override
  State<AttendanceManagementView> createState() =>
      _AttendanceManagementViewState();
}

class _AttendanceManagementViewState extends State<AttendanceManagementView> {
  static const List<String> _shifts = ['Morning', 'Evening', 'Night'];
  static const List<String> _statuses = [
    'Present',
    'Present - Duty Completed',
    'Present - OUT Pending',
    'Absent',
    'Leave',
    'Weekly Off',
    'Half Day',
  ];

  int _activeTab = 0; // 0: Dashboard, 1: Staff Attendance, 2: Reports, 3: Correction Requests, 4: Leave Requests
  DateTime _selectedDate = DateTime.now();
  String _selectedShiftFilter = 'All';
  String _selectedRoleId = 'All';
  String _selectedDepartmentId = 'All';
  String _selectedStatusFilter = 'All';
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();

  bool _isLoading = true;
  String? _error;
  Timer? _autoRefreshTimer;

  List<Map<String, dynamic>> _roles = [];
  List<Map<String, dynamic>> _departments = [];
  List<Map<String, dynamic>> _employees = [];
  List<Map<String, dynamic>> _records = [];
  List<Map<String, dynamic>> _correctionRequests = [];
  List<Map<String, dynamic>> _leaveRequests = [];
  Map<String, dynamic> _dashboard = {};
  String _correctionStatusFilter = 'Pending';
  String _leaveStatusFilter = 'Pending';

  // Reports state
  String _reportType = 'daily';
  DateTime _reportMonth = DateTime.now();
  String _reportEmployeeId = '';
  bool _isLoadingReport = false;
  List<Map<String, dynamic>> _reportRows = [];

  String get _baseUrl => ApiEndpoints.baseUrl;
  String get _isoDate => DateFormat('yyyy-MM-dd').format(_selectedDate);
  String get _isoMonth => DateFormat('yyyy-MM').format(_reportMonth);

  @override
  void initState() {
    super.initState();
    _loadAllData();
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && !_isLoading) {
        _loadAllData(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAllData({bool silent = false}) async {
    if (!mounted) return;
    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final responses = await Future.wait([
        ApiService.get('$_baseUrl/attendance/roles'),
        ApiService.get('$_baseUrl/attendance/departments'),
        ApiService.get('$_baseUrl/attendance/employees'),
        ApiService.get('$_baseUrl/attendance/dashboard?date=$_isoDate'),
        ApiService.get('$_baseUrl/attendance/records?date=$_isoDate'),
        ApiService.get('$_baseUrl/attendance/correction-requests'),
        ApiService.get('$_baseUrl/attendance/leave-requests'),
      ]);

      final roleBody = ApiService.decodeJsonResponse(responses[0]);
      final deptBody = ApiService.decodeJsonResponse(responses[1]);
      final empBody = ApiService.decodeJsonResponse(responses[2]);
      final dashBody = ApiService.decodeJsonResponse(responses[3]);
      final recBody = ApiService.decodeJsonResponse(responses[4]);
      final corrBody = ApiService.decodeJsonResponse(responses[5]);
      final leaveBody = ApiService.decodeJsonResponse(responses[6]);

      if (!mounted) return;
      setState(() {
        _roles = List<Map<String, dynamic>>.from(roleBody['data'] ?? []);
        _departments = List<Map<String, dynamic>>.from(deptBody['data'] ?? []);
        _employees = List<Map<String, dynamic>>.from(empBody['data'] ?? []);
        _dashboard = Map<String, dynamic>.from(dashBody['data'] ?? {});
        _records = List<Map<String, dynamic>>.from(recBody['data'] ?? []);
        _correctionRequests = List<Map<String, dynamic>>.from(corrBody['data'] ?? []);
        _leaveRequests = List<Map<String, dynamic>>.from(leaveBody['data'] ?? []);
        if (_reportEmployeeId.isEmpty && _employees.isNotEmpty) {
          _reportEmployeeId = _employees.first['id'].toString();
        }
        _isLoading = false;
      });
      if (_activeTab == 2) {
        await _loadReport();
      }
    } catch (e) {
      if (!mounted || silent) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _loadReport() async {
    if (!mounted) return;
    setState(() => _isLoadingReport = true);
    try {
      final params = <String, String>{
        'report_type': _reportType,
        'date': _isoDate,
        'month': _isoMonth,
      };
      if (_selectedRoleId != 'All') {
        params['role_id'] = _selectedRoleId;
      }
      if (_reportType == 'employee' && _reportEmployeeId.isNotEmpty) {
        params['employee_id'] = _reportEmployeeId;
      }
      final uri = Uri.parse('$_baseUrl/attendance/reports')
          .replace(queryParameters: params);
      final resp = await ApiService.get(uri.toString());
      final body = ApiService.decodeJsonResponse(resp);
      if (!mounted) return;
      setState(() {
        _reportRows = List<Map<String, dynamic>>.from(body['data'] ?? []);
        _isLoadingReport = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingReport = false);
      _showBanner(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  void _showBanner(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor: isError ? AppTheme.dangerColor : const Color(0xFF16A34A),
      ),
    );
  }

  String _formatMinutes(dynamic rawMins) {
    final mins = int.tryParse(rawMins?.toString() ?? '0') ?? 0;
    if (mins <= 0) return '0h 00m';
    final h = mins ~/ 60;
    final m = mins % 60;
    return '${h}h ${m.toString().padLeft(2, '0')}m';
  }

  String _shiftTimingLabel(String shift) {
    switch (shift) {
      case 'Morning':
        return 'Morning (6:00 AM – 2:00 PM)';
      case 'Evening':
        return 'Evening (2:00 PM – 10:00 PM)';
      case 'Night':
        return 'Night (10:00 PM – 6:00 AM)';
      default:
        return shift;
    }
  }

  TimeOfDay _defaultInTime(String shift) {
    switch (shift) {
      case 'Evening':
        return const TimeOfDay(hour: 14, minute: 0);
      case 'Night':
        return const TimeOfDay(hour: 22, minute: 0);
      default:
        return const TimeOfDay(hour: 6, minute: 0);
    }
  }

  TimeOfDay _defaultOutTime(String shift) {
    switch (shift) {
      case 'Evening':
        return const TimeOfDay(hour: 22, minute: 0);
      case 'Night':
        return const TimeOfDay(hour: 6, minute: 0);
      default:
        return const TimeOfDay(hour: 14, minute: 0);
    }
  }

  String _toHhMm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  TimeOfDay? _parseHhMm(String? s) {
    if (s == null || !s.contains(':')) return null;
    final parts = s.split(':');
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return TimeOfDay(hour: h, minute: m);
  }

  String _formatTimeDisplay(String? hhMm) {
    final t = _parseHhMm(hhMm);
    if (t == null) return '--';
    final dt = DateTime(2026, 1, 1, t.hour, t.minute);
    return DateFormat('hh:mm a').format(dt);
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Present':
      case 'Present - Duty Completed':
        return const Color(0xFF16A34A);
      case 'Present - OUT Pending':
      case 'Leave':
        return const Color(0xFFD97706);
      case 'Absent':
        return const Color(0xFFDC2626);
      case 'Half Day':
        return const Color(0xFF0284C7);
      case 'Weekly Off':
        return const Color(0xFF7C3AED);
      default:
        return const Color(0xFF64748B);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() => _selectedDate = picked);
      await _loadAllData();
    }
  }

  Future<void> _showEditAttendanceDialog(Map<String, dynamic> rec) async {
    final formKey = GlobalKey<FormState>();
    String shift = rec['shift_name']?.toString() ?? 'Morning';
    String status = rec['status']?.toString() ?? 'Present';
    TimeOfDay? inTime = _parseHhMm(rec['in_time']?.toString()) ?? _defaultInTime(shift);
    TimeOfDay? outTime = _parseHhMm(rec['out_time']?.toString()) ?? _defaultOutTime(shift);
    final remarksCtrl = TextEditingController(text: rec['remarks']?.toString() ?? '');
    final reasonCtrl = TextEditingController();
    bool isSaving = false;
    String? dialogError;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setD) {
          final showTimes = status.startsWith('Present') || status == 'Half Day';
          return AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.edit_calendar_outlined, color: AppTheme.primaryColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Edit Attendance: ${rec['employee_name'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: widget.isMobile ? double.infinity : 440,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (dialogError != null) ...[
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFF87171)),
                          ),
                          child: Text(
                            dialogError!,
                            style: const TextStyle(
                              color: Color(0xFFDC2626),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      DropdownButtonFormField<String>(
                        initialValue: shift,
                        decoration: AppTheme.standardInputDecoration(
                          label: 'Shift *',
                          prefixIcon: Icons.schedule_outlined,
                        ),
                        items: _shifts
                            .map((s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(_shiftTimingLabel(s), style: const TextStyle(fontSize: 13)),
                                ))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setD(() => shift = val);
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: status,
                        decoration: AppTheme.standardInputDecoration(
                          label: 'Status *',
                          prefixIcon: Icons.verified_user_outlined,
                        ),
                        items: _statuses
                            .map((s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(s, style: const TextStyle(fontSize: 13)),
                                ))
                            .toList(),
                        onChanged: (val) {
                          if (val != null) setD(() => status = val);
                        },
                      ),
                      if (showTimes) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () async {
                                  final picked = await showTimePicker(
                                    context: dialogCtx,
                                    initialTime: inTime ?? _defaultInTime(shift),
                                  );
                                  if (picked != null) setD(() => inTime = picked);
                                },
                                child: InputDecorator(
                                  decoration: AppTheme.standardInputDecoration(
                                    label: 'IN Time',
                                    prefixIcon: Icons.login_rounded,
                                  ),
                                  child: Text(
                                    inTime != null ? _formatTimeDisplay(_toHhMm(inTime!)) : 'Select',
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: InkWell(
                                onTap: () async {
                                  final picked = await showTimePicker(
                                    context: dialogCtx,
                                    initialTime: outTime ?? _defaultOutTime(shift),
                                  );
                                  if (picked != null) setD(() => outTime = picked);
                                },
                                child: InputDecorator(
                                  decoration: AppTheme.standardInputDecoration(
                                    label: 'OUT Time',
                                    prefixIcon: Icons.logout_rounded,
                                  ),
                                  child: Text(
                                    outTime != null ? _formatTimeDisplay(_toHhMm(outTime!)) : 'Select',
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: remarksCtrl,
                        decoration: AppTheme.standardInputDecoration(
                          label: 'Remarks (Optional)',
                          prefixIcon: Icons.notes_outlined,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: reasonCtrl,
                        maxLines: 2,
                        decoration: AppTheme.standardInputDecoration(
                          label: 'Correction Reason *',
                          prefixIcon: Icons.edit_note_rounded,
                          hintText: 'Mandatory reason for audit log',
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Correction reason is mandatory'
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSaving ? null : () => Navigator.pop(dialogCtx, false),
                style: AppTheme.cancelButton,
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                style: AppTheme.primaryButton,
                onPressed: isSaving
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setD(() {
                          isSaving = true;
                          dialogError = null;
                        });
                        try {
                          final resp = await ApiService.put(
                            '$_baseUrl/attendance/${rec['id']}',
                            {
                              'shift_name': shift,
                              'status': status,
                              'in_time': showTimes && inTime != null ? _toHhMm(inTime!) : null,
                              'out_time': showTimes && outTime != null ? _toHhMm(outTime!) : null,
                              'remarks': remarksCtrl.text.trim(),
                              'reason': reasonCtrl.text.trim(),
                            },
                          );
                          final body = ApiService.decodeJsonResponse(resp);
                          if (resp.statusCode == 200 && body['success'] == true) {
                            if (dialogCtx.mounted) Navigator.pop(dialogCtx, true);
                          } else {
                            throw Exception(body['message'] ?? 'Failed to update attendance');
                          }
                        } catch (e) {
                          setD(() {
                            isSaving = false;
                            dialogError = e.toString().replaceFirst('Exception: ', '');
                          });
                        }
                      },
                child: isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Update & Log Audit'),
              ),
            ],
          );
        },
      ),
    );

    if (saved == true) {
      _showBanner('Attendance updated and audit log saved.');
      await _loadAllData();
    }
  }

  Future<void> _showAuditLogsDialog(Map<String, dynamic> rec) async {
    List<dynamic> logs = [];
    bool loading = true;
    String? err;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setD) {
          if (loading && err == null && logs.isEmpty) {
            ApiService.get('$_baseUrl/attendance/${rec['id']}/audit-logs').then((resp) {
              final body = ApiService.decodeJsonResponse(resp);
              if (!dialogCtx.mounted) return;
              setD(() {
                loading = false;
                if (resp.statusCode == 200 && body['success'] == true) {
                  logs = body['data'] ?? [];
                } else {
                  err = body['message'] ?? 'Failed to fetch audit logs';
                }
              });
            }).catchError((e) {
              if (!dialogCtx.mounted) return;
              setD(() {
                loading = false;
                err = e.toString().replaceFirst('Exception: ', '');
              });
            });
          }

          return AlertDialog(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                const Icon(Icons.history_rounded, color: AppTheme.primaryColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Audit Log: ${rec['employee_name'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: widget.isMobile ? double.infinity : 540,
              height: 360,
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : err != null
                      ? Center(child: Text(err!, style: const TextStyle(color: AppTheme.dangerColor)))
                      : logs.isEmpty
                          ? const Center(
                              child: Text(
                                'No edits recorded for this attendance entry.',
                                style: TextStyle(color: AppTheme.textSecondaryColor),
                              ),
                            )
                          : ListView.separated(
                              itemCount: logs.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 10),
                              itemBuilder: (_, idx) {
                                final l = logs[idx];
                                final oldV = l['old_values'] as Map? ?? {};
                                final newV = l['new_values'] as Map? ?? {};
                                final ts = DateTime.tryParse(l['created_at']?.toString() ?? '');
                                return Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: AppTheme.borderColor),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'By: ${l['admin_name'] ?? 'Admin'} (ID: ${l['admin_id']})',
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                                          ),
                                          Text(
                                            ts != null ? DateFormat('dd MMM yyyy • hh:mm a').format(ts.toLocal()) : '-',
                                            style: const TextStyle(fontSize: 11, color: AppTheme.textSecondaryColor),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'Reason: ${l['reason'] ?? '-'}',
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.primaryColor),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'Old: ${oldV['status'] ?? '-'} (${oldV['shift_name'] ?? '-'}, ${oldV['in_time'] ?? '--'} - ${oldV['out_time'] ?? '--'})',
                                        style: const TextStyle(fontSize: 11.5, color: Color(0xFFDC2626)),
                                      ),
                                      Text(
                                        'New: ${newV['status'] ?? '-'} (${newV['shift_name'] ?? '-'}, ${newV['in_time'] ?? '--'} - ${newV['out_time'] ?? '--'})',
                                        style: const TextStyle(fontSize: 11.5, color: Color(0xFF16A34A), fontWeight: FontWeight.w600),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Padding(
          padding: EdgeInsets.fromLTRB(
            widget.isMobile ? 16 : 24,
            widget.isMobile ? 14 : 20,
            widget.isMobile ? 16 : 24,
            12,
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 10,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.fact_check_outlined, color: AppTheme.primaryColor, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Attendance Management',
                        style: AppTheme.pageTitleStyle(context, isMobile: widget.isMobile),
                      ),
                      const Text(
                        '24/7 Shift Attendance, Working Hours, Audit Logs & Reports',
                        style: TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickDate,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: AppTheme.borderColor),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.calendar_today, size: 15, color: AppTheme.primaryColor),
                    label: Text(
                      DateFormat('dd MMM yyyy').format(_selectedDate),
                      style: const TextStyle(color: AppTheme.textPrimaryColor, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: 'Refresh',
                    child: SizedBox(
                      height: 40,
                      width: 40,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: AppTheme.borderColor),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: _loadAllData,
                        child: const Icon(Icons.refresh_rounded, size: 19, color: AppTheme.primaryColor),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Sub-Tabs
        Padding(
          padding: EdgeInsets.symmetric(horizontal: widget.isMobile ? 16 : 24),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildSubTab(0, Icons.dashboard_outlined, 'Dashboard'),
                  const SizedBox(width: 4),
                  _buildSubTab(1, Icons.visibility_outlined, 'Staff Attendance'),
                  const SizedBox(width: 4),
                  _buildSubTab(
                    3,
                    Icons.pending_actions_outlined,
                    'Corrections (${_correctionRequests.where((c) => c['status'] == 'Pending').length})',
                  ),
                  const SizedBox(width: 4),
                  _buildSubTab(
                    4,
                    Icons.event_busy_outlined,
                    'Leave Requests (${_leaveRequests.where((l) => l['status'] == 'Pending').length})',
                  ),
                  const SizedBox(width: 4),
                  _buildSubTab(2, Icons.assessment_outlined, 'Reports & Export'),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Body
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!, style: const TextStyle(color: AppTheme.dangerColor)),
                          const SizedBox(height: 12),
                          ElevatedButton(onPressed: _loadAllData, child: const Text('Retry')),
                        ],
                      ),
                    )
                  : _activeTab == 0
                      ? _buildDashboardTab()
                      : (_activeTab == 1
                          ? _buildMarkAttendanceTab()
                          : (_activeTab == 3
                              ? _buildCorrectionRequestsTab()
                              : (_activeTab == 4
                                  ? _buildLeaveRequestsTab()
                                  : _buildReportsTab()))),
        ),
      ],
    );
  }

  Widget _buildSubTab(int index, IconData icon, String label) {
    final isSelected = _activeTab == index;
    return InkWell(
      onTap: () {
        setState(() => _activeTab = index);
        if (index == 2 && _reportRows.isEmpty) {
          _loadReport();
        }
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected
              ? [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4, offset: const Offset(0, 1))]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: isSelected ? AppTheme.primaryColor : AppTheme.textSecondaryColor),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: isSelected ? AppTheme.primaryColor : AppTheme.textSecondaryColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDashboardTab() {
    final roleSummary = List<Map<String, dynamic>>.from(_dashboard['role_summary'] ?? []);
    final deptSummary = List<Map<String, dynamic>>.from(_dashboard['department_summary'] ?? []);
    final missedOutAlerts = List<Map<String, dynamic>>.from(_dashboard['missed_out_alerts'] ?? []);
    final kpis = [
      ('Present', '${_dashboard['present_today'] ?? 0}', Icons.check_circle_outline, const Color(0xFF16A34A)),
      ('Duty Completed', '${_dashboard['duty_completed'] ?? 0}', Icons.verified_outlined, const Color(0xFF059669)),
      ('OUT Pending', '${_dashboard['out_pending'] ?? 0}', Icons.pending_actions_outlined, const Color(0xFFD97706)),
      ('Absent', '${_dashboard['absent_today'] ?? 0}', Icons.cancel_outlined, const Color(0xFFDC2626)),
      ('Approved Leave', '${_dashboard['on_leave'] ?? 0}', Icons.event_busy_outlined, const Color(0xFF7C3AED)),
      ('Total Staff', '${_dashboard['total_employees'] ?? 0}', Icons.groups_outlined, AppTheme.primaryColor),
    ];

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(widget.isMobile ? 16 : 24, 0, widget.isMobile ? 16 : 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (ctx, box) {
              final crossAxisCount = box.maxWidth >= 1050 ? 6 : (box.maxWidth >= 600 ? 3 : 2);
              final itemWidth = (box.maxWidth - (crossAxisCount - 1) * 12) / crossAxisCount;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: kpis.map((k) {
                  return SizedBox(
                    width: itemWidth,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppTheme.borderColor),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: k.$4.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(k.$3, color: k.$4, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  k.$2,
                                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: k.$4),
                                ),
                                Text(
                                  k.$1,
                                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.textSecondaryColor),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          const SizedBox(height: 18),

          // Missed OUT Notifications
          if (missedOutAlerts.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFFCD34D)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.notifications_active_outlined, color: Color(0xFFD97706), size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'Missed OUT Punch Notifications (${missedOutAlerts.length})',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF92400E)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...missedOutAlerts.map((m) {
                    final dt = DateTime.tryParse(m['attendance_date']?.toString() ?? '');
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${m['employee_name']} (${m['role_name'] ?? 'Staff'}) • ${dt != null ? DateFormat('dd MMM').format(dt) : ''} • ${m['shift_name']} Shift (IN: ${_formatTimeDisplay(m['in_time']?.toString())}, OUT: Pending)',
                              style: const TextStyle(fontSize: 12.5, color: Color(0xFF78350F), fontWeight: FontWeight.w600),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => _showEditAttendanceDialog(m),
                            icon: const Icon(Icons.edit_outlined, size: 15),
                            label: const Text('Correct', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 18),
          ],

          // Department-wise Attendance Summary
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Department-wise Attendance Summary',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
                const Divider(height: 1, color: AppTheme.borderColor),
                if (deptSummary.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('No department attendance data found.')),
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                      columns: const [
                        DataColumn(label: Text('Department', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Total', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Present', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Duty Completed', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('OUT Pending', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Absent', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Leave', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Unmarked', style: TextStyle(fontWeight: FontWeight.bold))),
                      ],
                      rows: deptSummary.map((d) {
                        return DataRow(
                          cells: [
                            DataCell(Text(d['department_name']?.toString() ?? 'General', style: const TextStyle(fontWeight: FontWeight.w600))),
                            DataCell(Text('${d['total_employees'] ?? 0}')),
                            DataCell(Text('${d['present'] ?? 0}', style: const TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.bold))),
                            DataCell(Text('${d['duty_completed'] ?? 0}', style: const TextStyle(color: Color(0xFF059669), fontWeight: FontWeight.bold))),
                            DataCell(Text('${d['out_pending'] ?? 0}', style: const TextStyle(color: Color(0xFFD97706), fontWeight: FontWeight.bold))),
                            DataCell(Text('${d['absent'] ?? 0}', style: const TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.bold))),
                            DataCell(Text('${d['leave'] ?? 0}', style: const TextStyle(color: Color(0xFF7C3AED), fontWeight: FontWeight.bold))),
                            DataCell(Text('${d['unmarked'] ?? 0}', style: const TextStyle(color: AppTheme.textSecondaryColor))),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Role-wise Attendance Summary
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Role-wise Attendance Summary',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Unmarked: ${_dashboard['unmarked'] ?? 0}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textSecondaryColor),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppTheme.borderColor),
                if (roleSummary.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('No role attendance data found.')),
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                      columns: const [
                        DataColumn(label: Text('Role', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Total', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Present', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Absent', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Leave', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Half Day', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Weekly Off', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Unmarked', style: TextStyle(fontWeight: FontWeight.bold))),
                      ],
                      rows: roleSummary.map((d) {
                        return DataRow(
                          cells: [
                            DataCell(Text(d['role_name']?.toString() ?? 'Staff', style: const TextStyle(fontWeight: FontWeight.w600))),
                            DataCell(Text('${d['total_employees'] ?? 0}')),
                            DataCell(Text('${d['present'] ?? 0}', style: const TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.bold))),
                            DataCell(Text('${d['absent'] ?? 0}', style: const TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.bold))),
                            DataCell(Text('${d['leave'] ?? 0}', style: const TextStyle(color: Color(0xFFD97706), fontWeight: FontWeight.bold))),
                            DataCell(Text('${d['half_day'] ?? 0}', style: const TextStyle(color: Color(0xFF0284C7), fontWeight: FontWeight.bold))),
                            DataCell(Text('${d['weekly_off'] ?? 0}')),
                            DataCell(Text('${d['unmarked'] ?? 0}', style: const TextStyle(color: AppTheme.textSecondaryColor))),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMarkAttendanceTab() {
    final q = _searchQuery.trim().toLowerCase();

    // Build rows: for a selected shift (Morning/Evening/Night), show all matching employees with their record for that shift (or unmarked)
    // When 'All' is selected, show all marked records for the date plus unmarked employees
    final List<Map<String, dynamic>> displayRows = [];
    for (final emp in _employees) {
      final empRoleId = emp['role_id']?.toString();
      if (_selectedRoleId != 'All' && empRoleId != _selectedRoleId) continue;
      final empDeptId = emp['department_id']?.toString();
      if (_selectedDepartmentId != 'All' && empDeptId != _selectedDepartmentId) continue;

      final empName = (emp['fullname'] ?? '').toString().toLowerCase();
      final empUid = (emp['staff_unique_id'] ?? 'EMP-${emp['id']}').toString().toLowerCase();
      if (q.isNotEmpty && !empName.contains(q) && !empUid.contains(q)) continue;

      final empRecs = _records.where((r) => r['employee_id']?.toString() == emp['id']?.toString()).toList();
      if (_selectedShiftFilter == 'All') {
        if (empRecs.isEmpty) {
          if (_selectedStatusFilter == 'All' || _selectedStatusFilter == 'Unmarked') {
            displayRows.add({'employee': emp, 'record': null});
          }
        } else {
          for (final r in empRecs) {
            if (_selectedStatusFilter == 'All' || r['status'] == _selectedStatusFilter) {
              displayRows.add({'employee': emp, 'record': r});
            }
          }
        }
      } else {
        final matchRec = empRecs.where((r) => r['shift_name'] == _selectedShiftFilter).toList();
        final rec = matchRec.isNotEmpty ? matchRec.first : null;
        final curStatus = rec != null ? (rec['status']?.toString() ?? 'Unmarked') : 'Unmarked';
        if (_selectedStatusFilter == 'All' || curStatus == _selectedStatusFilter) {
          displayRows.add({'employee': emp, 'record': rec});
        }
      }
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(widget.isMobile ? 16 : 24, 0, widget.isMobile ? 16 : 24, 16),
      child: Column(
        children: [
          // Filter bar
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: widget.isMobile ? double.infinity : 230,
                  height: 40,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _searchQuery = v),
                    style: const TextStyle(fontSize: 13),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Search ID or name...',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 16),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
                SizedBox(
                  width: widget.isMobile ? double.infinity : 210,
                  height: 40,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedShiftFilter,
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    items: ['All', ..._shifts]
                        .map((s) => DropdownMenuItem(
                              value: s,
                              child: Text(s == 'All' ? 'All Shifts' : _shiftTimingLabel(s), style: const TextStyle(fontSize: 12.5)),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedShiftFilter = val);
                    },
                  ),
                ),
                SizedBox(
                  width: widget.isMobile ? double.infinity : 175,
                  height: 40,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedRoleId,
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    items: [
                      const DropdownMenuItem(value: 'All', child: Text('All Roles', style: TextStyle(fontSize: 12.5))),
                      ..._roles.map((d) => DropdownMenuItem(
                            value: d['id'].toString(),
                            child: Text(d['role_name']?.toString() ?? d['name']?.toString() ?? '', style: const TextStyle(fontSize: 12.5)),
                          )),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedRoleId = val);
                    },
                  ),
                ),
                SizedBox(
                  width: widget.isMobile ? double.infinity : 175,
                  height: 40,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedDepartmentId,
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    items: [
                      const DropdownMenuItem(value: 'All', child: Text('All Departments', style: TextStyle(fontSize: 12.5))),
                      ..._departments.map((d) => DropdownMenuItem(
                            value: d['id'].toString(),
                            child: Text(d['name']?.toString() ?? '', style: const TextStyle(fontSize: 12.5)),
                          )),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedDepartmentId = val);
                    },
                  ),
                ),
                SizedBox(
                  width: widget.isMobile ? double.infinity : 150,
                  height: 40,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedStatusFilter,
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    items: ['All', 'Unmarked', ..._statuses]
                        .map((s) => DropdownMenuItem(
                              value: s,
                              child: Text(s == 'All' ? 'All Statuses' : s, style: const TextStyle(fontSize: 12.5)),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedStatusFilter = val);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Roster List / Table
          Expanded(
            child: displayRows.isEmpty
                ? const Center(child: Text('No employees match the selected filters.'))
                : LayoutBuilder(
                    builder: (ctx, box) {
                      if (!widget.isMobile && box.maxWidth >= 860) {
                        return Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppTheme.borderColor),
                          ),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                decoration: AppTheme.tableHeaderDecoration(context),
                                child: Row(
                                  children: [
                                    AppTheme.tableHeaderCell(context: context, label: 'Employee', flex: 3),
                                    AppTheme.tableHeaderCell(context: context, label: 'Role', flex: 2),
                                    AppTheme.tableHeaderCell(context: context, label: 'Shift', flex: 2),
                                    AppTheme.tableHeaderCell(context: context, label: 'IN / OUT', flex: 2),
                                    AppTheme.tableHeaderCell(context: context, label: 'Hours', flex: 2),
                                    AppTheme.tableHeaderCell(context: context, label: 'Status', flex: 2),
                                    SizedBox(
                                      width: 150,
                                      child: AppTheme.tableHeaderCell(
                                        context: context,
                                        label: 'Actions',
                                        flex: 0,
                                        textAlign: TextAlign.center,
                                        mainAxisAlignment: MainAxisAlignment.center,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: ListView.separated(
                                  itemCount: displayRows.length,
                                  separatorBuilder: (_, _) => const Divider(height: 1, color: AppTheme.borderColor),
                                  itemBuilder: (_, idx) {
                                    final emp = displayRows[idx]['employee'] as Map<String, dynamic>;
                                    final rec = displayRows[idx]['record'] as Map<String, dynamic>?;
                                    final status = rec?['status']?.toString() ?? 'Unmarked';
                                    final statusCol = _statusColor(status);
                                    final otMins = int.tryParse(rec?['overtime_minutes']?.toString() ?? '0') ?? 0;

                                    return Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            flex: 3,
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  emp['fullname']?.toString() ?? '',
                                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                                Text(
                                                  '${emp['staff_unique_id'] ?? 'EMP-${emp['id']}'} • ${emp['role'] ?? ''}',
                                                  style: const TextStyle(fontSize: 11, color: AppTheme.textSecondaryColor),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Text(
                                              emp['role']?.toString() ?? emp['role_name']?.toString() ?? 'Staff',
                                              style: const TextStyle(fontSize: 12.5),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Text(
                                              rec?['shift_name']?.toString() ??
                                                  (_selectedShiftFilter == 'All' ? '--' : _selectedShiftFilter),
                                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                            ),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  rec != null
                                                      ? '${_formatTimeDisplay(rec['in_time']?.toString())} - ${_formatTimeDisplay(rec['out_time']?.toString())}'
                                                      : '--',
                                                  style: const TextStyle(fontSize: 12),
                                                ),
                                                if (rec != null && rec['in_time'] != null && rec['out_time'] == null)
                                                  const Text(
                                                    'LIVE: Punched IN',
                                                    style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF16A34A)),
                                                  ),
                                              ],
                                            ),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  rec != null ? _formatMinutes(rec['working_minutes']) : '--',
                                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                                                ),
                                                if (otMins > 0)
                                                  Text(
                                                    'OT: ${_formatMinutes(otMins)}',
                                                    style: const TextStyle(fontSize: 10.5, color: Color(0xFF0284C7), fontWeight: FontWeight.bold),
                                                  ),
                                              ],
                                            ),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Align(
                                              alignment: Alignment.centerLeft,
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                decoration: BoxDecoration(
                                                  color: statusCol.withValues(alpha: 0.1),
                                                  borderRadius: BorderRadius.circular(6),
                                                  border: Border.all(color: statusCol.withValues(alpha: 0.3)),
                                                ),
                                                child: Text(
                                                  status,
                                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusCol),
                                                ),
                                              ),
                                            ),
                                          ),
                                          SizedBox(
                                            width: 150,
                                            child: Row(
                                              mainAxisAlignment: MainAxisAlignment.end,
                                              children: [
                                                if (rec == null)
                                                  const Text(
                                                    'Not Marked',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: AppTheme.textSecondaryColor,
                                                      fontStyle: FontStyle.italic,
                                                    ),
                                                  )
                                                else ...[
                                                  OutlinedButton(
                                                    style: OutlinedButton.styleFrom(
                                                      foregroundColor: AppTheme.primaryColor,
                                                      side: const BorderSide(color: AppTheme.borderColor),
                                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                                    ),
                                                    onPressed: () => _showEditAttendanceDialog(rec),
                                                    child: const Text('Edit', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                                  ),
                                                  const SizedBox(width: 4),
                                                  IconButton(
                                                    icon: const Icon(Icons.history_rounded, size: 18, color: AppTheme.textSecondaryColor),
                                                    tooltip: 'Audit History',
                                                    constraints: const BoxConstraints(),
                                                    padding: const EdgeInsets.all(4),
                                                    onPressed: () => _showAuditLogsDialog(rec),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return ListView.separated(
                        itemCount: displayRows.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, idx) {
                          final emp = displayRows[idx]['employee'] as Map<String, dynamic>;
                          final rec = displayRows[idx]['record'] as Map<String, dynamic>?;
                          final status = rec?['status']?.toString() ?? 'Unmarked';
                          final statusCol = _statusColor(status);

                          return Container(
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
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(emp['fullname']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                          Text(
                                            '${emp['staff_unique_id'] ?? 'EMP-${emp['id']}'} • ${emp['role'] ?? emp['role_name'] ?? 'Staff'}',
                                            style: const TextStyle(fontSize: 11.5, color: AppTheme.textSecondaryColor),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: statusCol.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(status, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusCol)),
                                    ),
                                  ],
                                ),
                                if (rec != null) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    'Shift: ${rec['shift_name']} • ${_formatTimeDisplay(rec['in_time']?.toString())} - ${_formatTimeDisplay(rec['out_time']?.toString())} (${_formatMinutes(rec['working_minutes'])})',
                                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                                  ),
                                ],
                                const SizedBox(height: 10),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    if (rec == null)
                                      const Text(
                                        'Not Marked',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppTheme.textSecondaryColor,
                                          fontStyle: FontStyle.italic,
                                        ),
                                      )
                                    else ...[
                                      OutlinedButton.icon(
                                        onPressed: () => _showAuditLogsDialog(rec),
                                        icon: const Icon(Icons.history_rounded, size: 15),
                                        label: const Text('Audit'),
                                      ),
                                      const SizedBox(width: 8),
                                      ElevatedButton.icon(
                                        style: AppTheme.primaryButton,
                                        onPressed: () => _showEditAttendanceDialog(rec),
                                        icon: const Icon(Icons.edit_outlined, size: 15),
                                        label: const Text('Edit'),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  ({List<String> headers, List<List<String>> rows}) _buildExportData() {
    if (_reportType == 'monthly') {
      return (
        headers: ['Employee ID', 'Name', 'Role', 'Present', 'Absent', 'Leave', 'Half Day', 'Weekly Off', 'Total Hours', 'Overtime', 'Late (m)', 'Early (m)'],
        rows: _reportRows.map((r) => [
          r['employee_unique_id']?.toString() ?? '',
          r['employee_name']?.toString() ?? '',
          r['role_name']?.toString() ?? r['role']?.toString() ?? 'Staff',
          '${r['present_days'] ?? 0}',
          '${r['absent_days'] ?? 0}',
          '${r['leave_days'] ?? 0}',
          '${r['half_days'] ?? 0}',
          '${r['weekly_off_days'] ?? 0}',
          _formatMinutes(r['total_working_minutes']),
          _formatMinutes(r['total_overtime_minutes']),
          '${r['total_late_minutes'] ?? 0}',
          '${r['total_early_minutes'] ?? 0}',
        ]).toList(),
      );
    }
    if (_reportType == 'role') {
      return (
        headers: ['Role', 'Employees', 'Present', 'Absent', 'Leave', 'Half Day', 'Weekly Off', 'Total Hours', 'Overtime'],
        rows: _reportRows.map((r) => [
          r['role_name']?.toString() ?? r['role']?.toString() ?? 'Staff',
          '${r['active_employees'] ?? 0}',
          '${r['present_count'] ?? 0}',
          '${r['absent_count'] ?? 0}',
          '${r['leave_count'] ?? 0}',
          '${r['half_day_count'] ?? 0}',
          '${r['weekly_off_count'] ?? 0}',
          _formatMinutes(r['total_working_minutes']),
          _formatMinutes(r['total_overtime_minutes']),
        ]).toList(),
      );
    }
    return (
      headers: ['Date', 'Employee ID', 'Name', 'Role', 'Shift', 'IN', 'OUT', 'Hours', 'OT', 'Late (m)', 'Early (m)', 'Status'],
      rows: _reportRows.map((r) {
        final dt = DateTime.tryParse(r['attendance_date']?.toString() ?? '');
        return [
          dt != null ? DateFormat('dd-MMM-yyyy').format(dt) : '-',
          r['employee_unique_id']?.toString() ?? '',
          r['employee_name']?.toString() ?? '',
          r['role_name']?.toString() ?? r['role']?.toString() ?? 'Staff',
          r['shift_name']?.toString() ?? '',
          _formatTimeDisplay(r['in_time']?.toString()),
          _formatTimeDisplay(r['out_time']?.toString()),
          _formatMinutes(r['working_minutes']),
          _formatMinutes(r['overtime_minutes']),
          '${r['late_minutes'] ?? 0}',
          '${r['early_departure_minutes'] ?? 0}',
          r['status']?.toString() ?? '',
        ];
      }).toList(),
    );
  }

  Widget _buildReportsTab() {
    final exportData = _buildExportData();

    return Padding(
      padding: EdgeInsets.fromLTRB(widget.isMobile ? 16 : 24, 0, widget.isMobile ? 16 : 24, 16),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: widget.isMobile ? double.infinity : 220,
                  height: 40,
                  child: DropdownButtonFormField<String>(
                    initialValue: _reportType,
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'daily', child: Text('Daily Attendance Report', style: TextStyle(fontSize: 12.5))),
                      DropdownMenuItem(value: 'monthly', child: Text('Monthly Attendance Report', style: TextStyle(fontSize: 12.5))),
                      DropdownMenuItem(value: 'role', child: Text('Role-wise Report', style: TextStyle(fontSize: 12.5))),
                      DropdownMenuItem(value: 'employee', child: Text('Employee History', style: TextStyle(fontSize: 12.5))),
                      DropdownMenuItem(value: 'late_early', child: Text('Late & Early Departure', style: TextStyle(fontSize: 12.5))),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _reportType = val);
                        _loadReport();
                      }
                    },
                  ),
                ),
                SizedBox(
                  width: widget.isMobile ? double.infinity : 180,
                  height: 40,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedRoleId,
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    items: [
                      const DropdownMenuItem(value: 'All', child: Text('All Roles', style: TextStyle(fontSize: 12.5))),
                      ..._roles.map((d) => DropdownMenuItem(
                            value: d['id'].toString(),
                            child: Text(d['role_name']?.toString() ?? d['name']?.toString() ?? '', style: const TextStyle(fontSize: 12.5)),
                          )),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedRoleId = val);
                        _loadReport();
                      }
                    },
                  ),
                ),
                if (_reportType == 'monthly' || _reportType == 'role' || _reportType == 'employee')
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _reportMonth,
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2030),
                      );
                      if (picked != null) {
                        setState(() => _reportMonth = picked);
                        _loadReport();
                      }
                    },
                    icon: const Icon(Icons.calendar_month, size: 16),
                    label: Text(DateFormat('MMM yyyy').format(_reportMonth)),
                  ),
                if (_reportType == 'employee' && _employees.isNotEmpty)
                  SizedBox(
                    width: widget.isMobile ? double.infinity : 200,
                    height: 40,
                    child: DropdownButtonFormField<String>(
                      initialValue: _reportEmployeeId,
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      items: _employees
                          .map((e) => DropdownMenuItem(
                                value: e['id'].toString(),
                                child: Text(e['fullname']?.toString() ?? '', style: const TextStyle(fontSize: 12.5)),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _reportEmployeeId = val);
                          _loadReport();
                        }
                      },
                    ),
                  ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: _reportRows.isEmpty
                      ? null
                      : () => exportAttendanceCsv(
                            context: context,
                            filename: 'attendance_${_reportType}_$_isoDate',
                            headers: exportData.headers,
                            rows: exportData.rows,
                          ),
                  icon: const Icon(Icons.table_view_outlined, size: 16),
                  label: const Text('Export Excel', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: _reportRows.isEmpty
                      ? null
                      : () => printAttendancePdf(
                            context: context,
                            title: 'Attendance Report (${_reportType.toUpperCase()})',
                            subtitle: 'Generated on ${DateFormat('dd MMM yyyy hh:mm a').format(DateTime.now())}',
                            headers: exportData.headers,
                            rows: exportData.rows,
                          ),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                  label: const Text('Print / PDF', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          Expanded(
            child: _isLoadingReport
                ? const Center(child: CircularProgressIndicator())
                : _reportRows.isEmpty
                    ? const Center(
                        child: Text(
                          'No attendance records found for the selected report criteria.',
                          style: TextStyle(color: AppTheme.textSecondaryColor),
                        ),
                      )
                    : Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.borderColor),
                        ),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.vertical,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: DataTable(
                              headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                              columns: exportData.headers
                                  .map((h) => DataColumn(
                                        label: Text(h, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                                      ))
                                  .toList(),
                              rows: exportData.rows
                                  .map((row) => DataRow(
                                        cells: row
                                            .map((cell) => DataCell(Text(cell, style: const TextStyle(fontSize: 12.5))))
                                            .toList(),
                                      ))
                                  .toList(),
                            ),
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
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

  Future<void> _reviewCorrectionRequest(Map<String, dynamic> cr, String action) async {
    final remarksCtrl = TextEditingController();
    bool submitting = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text('$action Correction Request'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${cr['employee_name']} (${cr['role_name'] ?? 'Staff'})',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  'Requested: ${cr['requested_status']} (${_formatTimeDisplay(cr['requested_in_time']?.toString())} - ${_formatTimeDisplay(cr['requested_out_time']?.toString())})',
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text('Reason: ${cr['reason'] ?? '-'}', style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor)),
                const SizedBox(height: 12),
                TextField(
                  controller: remarksCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: action == 'Rejected' ? 'Rejection Reason *' : 'Admin Remarks (Optional)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: action == 'Approved' ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                foregroundColor: Colors.white,
              ),
              onPressed: submitting
                  ? null
                  : () async {
                      if (action == 'Rejected' && remarksCtrl.text.trim().isEmpty) {
                        _showSnack('Please enter a reason for rejecting this request.', isError: true);
                        return;
                      }
                      setDialogState(() => submitting = true);
                      try {
                        await ApiService.put('$_baseUrl/attendance/correction-requests/${cr['id']}/review', {
                          'action': action,
                          'admin_remarks': remarksCtrl.text.trim(),
                        });
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        _showSnack('Correction request ${action.toLowerCase()}.');
                        await _loadAllData();
                      } catch (e) {
                        setDialogState(() => submitting = false);
                        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
                      }
                    },
              child: Text(submitting ? 'Saving...' : action),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCorrectionRequestsTab() {
    final filtered = _correctionRequests.where((cr) {
      if (_correctionStatusFilter != 'All' && cr['status'] != _correctionStatusFilter) {
        return false;
      }
      if (_selectedRoleId != 'All' && cr['role_id']?.toString() != _selectedRoleId) {
        return false;
      }
      if (_selectedDepartmentId != 'All' && cr['department_id']?.toString() != _selectedDepartmentId) {
        return false;
      }
      return true;
    }).toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(widget.isMobile ? 16 : 24, 0, widget.isMobile ? 16 : 24, 16),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 170,
                  height: 40,
                  child: DropdownButtonFormField<String>(
                    initialValue: _correctionStatusFilter,
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    items: ['All', 'Pending', 'Approved', 'Rejected']
                        .map((s) => DropdownMenuItem(value: s, child: Text('Status: $s', style: const TextStyle(fontSize: 12.5))))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _correctionStatusFilter = val);
                    },
                  ),
                ),
                SizedBox(
                  width: 170,
                  height: 40,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedRoleId,
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    items: [
                      const DropdownMenuItem(value: 'All', child: Text('All Roles', style: TextStyle(fontSize: 12.5))),
                      ..._roles.map((d) => DropdownMenuItem(
                            value: d['id'].toString(),
                            child: Text(d['role_name']?.toString() ?? '', style: const TextStyle(fontSize: 12.5)),
                          )),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _selectedRoleId = val);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('No correction requests found.'))
                : ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final cr = filtered[idx];
                      final st = cr['status']?.toString() ?? 'Pending';
                      final stCol = st == 'Approved'
                          ? const Color(0xFF16A34A)
                          : (st == 'Rejected' ? const Color(0xFFDC2626) : const Color(0xFFD97706));
                      final dt = DateTime.tryParse(cr['attendance_date']?.toString() ?? '');
                      return Container(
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
                                Expanded(
                                  child: Text(
                                    '${cr['employee_name']} (${cr['employee_unique_id'] ?? ''}) • ${cr['role_name'] ?? 'Staff'}',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: stCol.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(st, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: stCol)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Date: ${dt != null ? DateFormat('dd MMM yyyy').format(dt) : '-'} • Shift: ${cr['shift_name'] ?? '-'} • Requested: ${cr['requested_status']} (${_formatTimeDisplay(cr['requested_in_time']?.toString())} - ${_formatTimeDisplay(cr['requested_out_time']?.toString())})',
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 4),
                            Text('Employee Reason: ${cr['reason'] ?? '-'}', style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor)),
                            if (cr['admin_remarks'] != null && cr['admin_remarks'].toString().isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text('Admin Remarks: ${cr['admin_remarks']}', style: const TextStyle(fontSize: 12, color: AppTheme.primaryColor)),
                            ],
                            if (st == 'Pending') ...[
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFFDC2626),
                                      side: const BorderSide(color: Color(0xFFDC2626)),
                                    ),
                                    onPressed: () => _reviewCorrectionRequest(cr, 'Rejected'),
                                    child: const Text('Reject'),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF16A34A),
                                      foregroundColor: Colors.white,
                                    ),
                                    onPressed: () => _reviewCorrectionRequest(cr, 'Approved'),
                                    child: const Text('Approve'),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _reviewLeaveRequest(Map<String, dynamic> lr, String action) async {
    final remarksCtrl = TextEditingController();
    bool allowOverride = false;
    bool submitting = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text('$action Leave Request'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${lr['employee_name']} (${lr['role_name'] ?? 'Staff'})',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text('Type: ${lr['leave_type'] ?? 'Leave'}', style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 4),
                Text('Reason: ${lr['reason'] ?? '-'}', style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor)),
                if (action == 'Approved') ...[
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: allowOverride,
                    onChanged: (v) => setDialogState(() => allowOverride = v ?? false),
                    title: const Text('Authorise normal punch during leave', style: TextStyle(fontSize: 12.5)),
                  ),
                ],
                const SizedBox(height: 8),
                TextField(
                  controller: remarksCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: action == 'Rejected' ? 'Rejection Reason *' : 'Admin Remarks (Optional)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: action == 'Approved' ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                foregroundColor: Colors.white,
              ),
              onPressed: submitting
                  ? null
                  : () async {
                      if (action == 'Rejected' && remarksCtrl.text.trim().isEmpty) {
                        _showSnack('Please enter a reason for rejecting this leave.', isError: true);
                        return;
                      }
                      setDialogState(() => submitting = true);
                      try {
                        await ApiService.put('$_baseUrl/attendance/leave-requests/${lr['id']}/review', {
                          'action': action,
                          'admin_override_punch': allowOverride,
                          'admin_remarks': remarksCtrl.text.trim(),
                        });
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        _showSnack('Leave request ${action.toLowerCase()}.');
                        await _loadAllData();
                      } catch (e) {
                        setDialogState(() => submitting = false);
                        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
                      }
                    },
              child: Text(submitting ? 'Saving...' : action),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLeaveRequestsTab() {
    final filtered = _leaveRequests.where((lr) {
      if (_leaveStatusFilter != 'All' && lr['status'] != _leaveStatusFilter) return false;
      if (_selectedRoleId != 'All' && lr['role_id']?.toString() != _selectedRoleId) return false;
      if (_selectedDepartmentId != 'All' && lr['department_id']?.toString() != _selectedDepartmentId) return false;
      return true;
    }).toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(widget.isMobile ? 16 : 24, 0, widget.isMobile ? 16 : 24, 16),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: 170,
                  height: 40,
                  child: DropdownButtonFormField<String>(
                    initialValue: _leaveStatusFilter,
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    items: ['All', 'Pending', 'Approved', 'Rejected']
                        .map((s) => DropdownMenuItem(value: s, child: Text('Status: $s', style: const TextStyle(fontSize: 12.5))))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _leaveStatusFilter = val);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('No leave requests found.'))
                : ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final lr = filtered[idx];
                      final st = lr['status']?.toString() ?? 'Pending';
                      final stCol = st == 'Approved'
                          ? const Color(0xFF16A34A)
                          : (st == 'Rejected' ? const Color(0xFFDC2626) : const Color(0xFFD97706));
                      final sDt = DateTime.tryParse(lr['start_date']?.toString() ?? '');
                      final eDt = DateTime.tryParse(lr['end_date']?.toString() ?? '');
                      return Container(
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
                                Expanded(
                                  child: Text(
                                    '${lr['employee_name']} (${lr['employee_unique_id'] ?? ''}) • ${lr['role_name'] ?? 'Staff'}',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: stCol.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(st, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: stCol)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${lr['leave_type'] ?? 'Leave'} • ${sDt != null ? DateFormat('dd MMM yyyy').format(sDt) : '-'} to ${eDt != null ? DateFormat('dd MMM yyyy').format(eDt) : '-'}',
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 4),
                            Text('Reason: ${lr['reason'] ?? '-'}', style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor)),
                            if (st == 'Pending') ...[
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFFDC2626),
                                      side: const BorderSide(color: Color(0xFFDC2626)),
                                    ),
                                    onPressed: () => _reviewLeaveRequest(lr, 'Rejected'),
                                    child: const Text('Reject'),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF16A34A),
                                      foregroundColor: Colors.white,
                                    ),
                                    onPressed: () => _reviewLeaveRequest(lr, 'Approved'),
                                    child: const Text('Approve & Mark Leave'),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

