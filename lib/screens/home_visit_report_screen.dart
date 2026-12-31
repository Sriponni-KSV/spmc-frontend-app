import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config/api_config.dart';
import '../services/api_service.dart';
import '../utils/app_theme.dart';
import '../utils/attendance_export.dart';

class HomeVisitReportScreen extends StatefulWidget {
  const HomeVisitReportScreen({super.key});

  @override
  State<HomeVisitReportScreen> createState() => _HomeVisitReportScreenState();
}

class _HomeVisitReportScreenState extends State<HomeVisitReportScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  String? _error;

  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _nurseSummary = [];
  List<Map<String, dynamic>> _visits = [];
  List<Map<String, dynamic>> _nurses = [];

  String _selectedNurseId = 'All';
  String _selectedStatus = 'All';
  DateTime? _startDate;
  DateTime? _endDate;

  final List<String> _statuses = const [
    'All',
    'Completed',
    'Pending',
    'In Progress',
    'Scheduled',
    'Missed',
    'Cancelled',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _fetchReport();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchReport() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final params = <String, String>{};
      if (_startDate != null) {
        params['start_date'] = DateFormat('yyyy-MM-dd').format(_startDate!);
      }
      if (_endDate != null) {
        params['end_date'] = DateFormat('yyyy-MM-dd').format(_endDate!);
      }
      if (_selectedNurseId != 'All') {
        params['nurse_id'] = _selectedNurseId;
      }
      if (_selectedStatus != 'All') {
        params['status'] = _selectedStatus;
      }
      final query = params.isEmpty
          ? ''
          : '?${params.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&')}';
      final res =
          await ApiService.get('${ApiEndpoints.baseUrl}/home-visits/report$query');
      final body = ApiService.decodeJsonResponse(res);
      if (res.statusCode < 200 || res.statusCode >= 300 || body['success'] != true) {
        throw Exception(body['message']?.toString() ?? 'Failed to load report');
      }
      final data = Map<String, dynamic>.from(body['data'] ?? {});
      if (!mounted) return;
      setState(() {
        _summary = Map<String, dynamic>.from(data['summary'] ?? {});
        _nurseSummary = List<Map<String, dynamic>>.from(
          (data['nurse_summary'] as List? ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map)),
        );
        _visits = List<Map<String, dynamic>>.from(
          (data['visits'] as List? ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map)),
        );
        _nurses = List<Map<String, dynamic>>.from(
          (data['nurses'] as List? ?? [])
              .map((e) => Map<String, dynamic>.from(e as Map)),
        );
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

  String _fmtDate(dynamic raw) {
    if (raw == null) return '-';
    final s = raw.toString().trim();
    if (s.isEmpty) return '-';
    final dt = DateTime.tryParse(s);
    if (dt != null) {
      final local = dt.isUtc ? dt.toLocal() : dt;
      return DateFormat('dd MMM yyyy').format(local);
    }
    return s;
  }

  String _fmtDateTime(dynamic tsRaw, dynamic timeFallback) {
    if (tsRaw != null && tsRaw.toString().trim().isNotEmpty) {
      final dt = DateTime.tryParse(tsRaw.toString().trim());
      if (dt != null) {
        final local = dt.isUtc ? dt.toLocal() : dt;
        return DateFormat('dd MMM, hh:mm a').format(local);
      }
    }
    if (timeFallback != null && timeFallback.toString().trim().isNotEmpty) {
      return timeFallback.toString().trim();
    }
    return '-';
  }

  String _fmtDuration(dynamic mins) {
    final m = int.tryParse('${mins ?? ''}');
    if (m == null) return '-';
    final h = m ~/ 60;
    final rem = m % 60;
    if (h > 0) return '${h}h ${rem}m';
    return '${rem}m';
  }

  void _exportCsv() {
    if (_tabController.index == 0) {
      exportAttendanceCsv(
        context: context,
        filename: 'home_visit_nurse_summary',
        headers: const [
          'Nurse Name',
          'Assigned Patients',
          'Attended Patients',
          'Total Visits',
          'Completed',
          'Pending',
          'In Progress',
          'Missed',
          'Cancelled',
        ],
        rows: _nurseSummary
            .map((n) => [
                  '${n['nurse_name'] ?? ''}',
                  '${n['assigned_patients'] ?? 0}',
                  '${n['attended_patients'] ?? 0}',
                  '${n['total_visits'] ?? 0}',
                  '${n['completed'] ?? 0}',
                  '${n['pending'] ?? 0}',
                  '${n['in_progress'] ?? 0}',
                  '${n['missed'] ?? 0}',
                  '${n['cancelled'] ?? 0}',
                ])
            .toList(),
      );
    } else {
      exportAttendanceCsv(
        context: context,
        filename: 'home_visit_details_report',
        headers: const [
          'Visit #',
          'Patient Name',
          'Patient ID',
          'Phone',
          'Nurse',
          'Shift',
          'Scheduled Date',
          'Scheduled Time',
          'Actual Check-In',
          'Actual Check-Out',
          'Duration',
          'Status',
          'Nurse Remarks',
        ],
        rows: _visits
            .map((v) => [
                  '${v['visit_number'] ?? v['id'] ?? ''}',
                  '${v['patient_name'] ?? ''}',
                  '${v['patient_display_id'] ?? ''}',
                  '${v['patient_phone'] ?? ''}',
                  '${v['nurse_name'] ?? ''}',
                  '${v['shift_name'] ?? ''}',
                  _fmtDate(v['scheduled_date']),
                  '${v['scheduled_time'] ?? '-'}',
                  _fmtDateTime(v['actual_start_at'], v['start_time']),
                  _fmtDateTime(v['actual_end_at'], v['end_time']),
                  _fmtDuration(v['duration_minutes']),
                  '${v['display_status'] ?? v['status'] ?? ''}',
                  '${v['nurse_remarks'] ?? ''}',
                ])
            .toList(),
      );
    }
  }

  void _exportPdf() {
    final rangeLabel = (_startDate == null && _endDate == null)
        ? 'All Dates'
        : '${_startDate != null ? DateFormat('dd MMM yyyy').format(_startDate!) : 'Start'} to ${_endDate != null ? DateFormat('dd MMM yyyy').format(_endDate!) : 'Today'}';

    if (_tabController.index == 0) {
      printAttendancePdf(
        context: context,
        title: 'Home Visit Care — Nurse-Wise Report',
        subtitle: 'Range: $rangeLabel • Status: $_selectedStatus',
        headers: const [
          'Nurse',
          'Assigned',
          'Attended',
          'Total',
          'Completed',
          'Pending',
          'Missed',
          'Cancelled',
        ],
        rows: _nurseSummary
            .map((n) => [
                  '${n['nurse_name'] ?? ''}',
                  '${n['assigned_patients'] ?? 0}',
                  '${n['attended_patients'] ?? 0}',
                  '${n['total_visits'] ?? 0}',
                  '${n['completed'] ?? 0}',
                  '${n['pending'] ?? 0}',
                  '${n['missed'] ?? 0}',
                  '${n['cancelled'] ?? 0}',
                ])
            .toList(),
      );
    } else {
      printAttendancePdf(
        context: context,
        title: 'Home Visit Care — Visit Details Report',
        subtitle: 'Range: $rangeLabel • Status: $_selectedStatus',
        headers: const [
          'Visit #',
          'Patient',
          'Nurse',
          'Scheduled',
          'Check-In',
          'Check-Out',
          'Duration',
          'Status',
        ],
        rows: _visits
            .map((v) => [
                  '${v['visit_number'] ?? v['id'] ?? ''}',
                  '${v['patient_name'] ?? ''}',
                  '${v['nurse_name'] ?? ''}',
                  '${_fmtDate(v['scheduled_date'])} ${v['scheduled_time'] ?? ''}',
                  _fmtDateTime(v['actual_start_at'], v['start_time']),
                  _fmtDateTime(v['actual_end_at'], v['end_time']),
                  _fmtDuration(v['duration_minutes']),
                  '${v['display_status'] ?? v['status'] ?? ''}',
                ])
            .toList(),
      );
    }
  }

  Future<void> _pickDate({required bool isStart}) async {
    final now = DateTime.now();
    final initial = (isStart ? _startDate : _endDate) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: DateTime(now.year + 2),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_endDate != null && _endDate!.isBefore(picked)) {
          _endDate = picked;
        }
      } else {
        _endDate = picked;
      }
    });
    await _fetchReport();
  }

  Color _statusColor(String status) {
    final s = status.toLowerCase();
    if (s == 'completed' || s == 'verified') return const Color(0xFF16A34A);
    if (s == 'missed' || s == 'cancelled' || s == 'stopped') {
      return const Color(0xFFDC2626);
    }
    if (s == 'in progress' || s == 'in_progress') return const Color(0xFF2563EB);
    return const Color(0xFFD97706);
  }

  Widget _statCard(String label, dynamic value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${value ?? 0}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width < 700;
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 0.5,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Home Visit Care Report',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            Text(
              'Nurse-wise attendance, visit timings, status & remarks',
              style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Export CSV',
            onPressed: _isLoading ? null : _exportCsv,
            icon: const Icon(Icons.download_outlined, color: AppTheme.primaryColor),
          ),
          IconButton(
            tooltip: 'Print / PDF',
            onPressed: _isLoading ? null : _exportPdf,
            icon: const Icon(Icons.print_outlined, color: AppTheme.primaryColor),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _fetchReport,
            icon: const Icon(Icons.refresh, color: AppTheme.primaryColor),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: [
          // Filters Bar
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: isMobile ? double.infinity : 200,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedNurseId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Nurse',
                      filled: true,
                      fillColor: Colors.white,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    items: [
                      const DropdownMenuItem(value: 'All', child: Text('All Nurses')),
                      ..._nurses.map(
                        (n) => DropdownMenuItem(
                          value: '${n['id']}',
                          child: Text(
                            '${n['fullname'] ?? 'Nurse'}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _selectedNurseId = v);
                      _fetchReport();
                    },
                  ),
                ),
                SizedBox(
                  width: isMobile ? double.infinity : 170,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedStatus,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Status',
                      filled: true,
                      fillColor: Colors.white,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    items: _statuses
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _selectedStatus = v);
                      _fetchReport();
                    },
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _pickDate(isStart: true),
                  icon: const Icon(Icons.calendar_today, size: 15),
                  label: Text(
                    _startDate != null
                        ? DateFormat('dd MMM yyyy').format(_startDate!)
                        : 'From Date',
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _pickDate(isStart: false),
                  icon: const Icon(Icons.event, size: 15),
                  label: Text(
                    _endDate != null
                        ? DateFormat('dd MMM yyyy').format(_endDate!)
                        : 'To Date',
                  ),
                ),
                if (_startDate != null ||
                    _endDate != null ||
                    _selectedNurseId != 'All' ||
                    _selectedStatus != 'All')
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _startDate = null;
                        _endDate = null;
                        _selectedNurseId = 'All';
                        _selectedStatus = 'All';
                      });
                      _fetchReport();
                    },
                    icon: const Icon(Icons.clear, size: 16),
                    label: const Text('Clear'),
                  ),
              ],
            ),
          ),

          // Summary KPIs
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: LayoutBuilder(
              builder: (context, constraints) {
                const spacing = 10.0;
                final maxW = constraints.maxWidth;
                final cols = maxW >= 960 ? 6 : (maxW >= 620 ? 3 : 2);
                final cardW = (maxW - spacing * (cols - 1)) / cols;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    SizedBox(
                      width: cardW,
                      child: _statCard(
                        'Total Visits',
                        _summary['total_visits'],
                        Icons.event_note_outlined,
                        AppTheme.primaryColor,
                      ),
                    ),
                    SizedBox(
                      width: cardW,
                      child: _statCard(
                        'Assigned Pts',
                        _summary['assigned_patients'],
                        Icons.people_outline,
                        const Color(0xFF0284C7),
                      ),
                    ),
                    SizedBox(
                      width: cardW,
                      child: _statCard(
                        'Attended Pts',
                        _summary['attended_patients'],
                        Icons.how_to_reg_outlined,
                        const Color(0xFF0D9488),
                      ),
                    ),
                    SizedBox(
                      width: cardW,
                      child: _statCard(
                        'Completed',
                        _summary['completed'],
                        Icons.check_circle_outline,
                        const Color(0xFF16A34A),
                      ),
                    ),
                    SizedBox(
                      width: cardW,
                      child: _statCard(
                        'Pending',
                        _summary['pending'],
                        Icons.pending_actions_outlined,
                        const Color(0xFFD97706),
                      ),
                    ),
                    SizedBox(
                      width: cardW,
                      child: _statCard(
                        'Missed',
                        _summary['missed'],
                        Icons.cancel_outlined,
                        const Color(0xFFDC2626),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          // Tabs
          Container(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              labelColor: AppTheme.primaryColor,
              unselectedLabelColor: const Color(0xFF64748B),
              indicatorColor: AppTheme.primaryColor,
              tabs: [
                Tab(text: 'Nurse-Wise Summary (${_nurseSummary.length})'),
                Tab(text: 'Visit Details (${_visits.length})'),
              ],
            ),
          ),

          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : (_error != null
                    ? Center(
                        child: Text(
                          _error!,
                          style: const TextStyle(color: AppTheme.dangerColor),
                        ),
                      )
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _buildNurseSummaryTab(),
                          _buildVisitDetailsTab(),
                        ],
                      )),
          ),
        ],
      ),
    );
  }

  Widget _buildNurseSummaryTab() {
    if (_nurseSummary.isEmpty) {
      return const Center(
        child: Text(
          'No nurse-wise Home Visit records found for the selected filters.',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
            columns: const [
              DataColumn(label: Text('Nurse Name', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Assigned Pts', style: TextStyle(fontWeight: FontWeight.bold)), numeric: true),
              DataColumn(label: Text('Attended Pts', style: TextStyle(fontWeight: FontWeight.bold)), numeric: true),
              DataColumn(label: Text('Total Visits', style: TextStyle(fontWeight: FontWeight.bold)), numeric: true),
              DataColumn(label: Text('Completed', style: TextStyle(fontWeight: FontWeight.bold)), numeric: true),
              DataColumn(label: Text('Pending', style: TextStyle(fontWeight: FontWeight.bold)), numeric: true),
              DataColumn(label: Text('In Progress', style: TextStyle(fontWeight: FontWeight.bold)), numeric: true),
              DataColumn(label: Text('Missed', style: TextStyle(fontWeight: FontWeight.bold)), numeric: true),
              DataColumn(label: Text('Cancelled', style: TextStyle(fontWeight: FontWeight.bold)), numeric: true),
            ],
            rows: _nurseSummary
                .map(
                  (n) => DataRow(
                    cells: [
                      DataCell(Text('${n['nurse_name'] ?? 'Unassigned'}', style: const TextStyle(fontWeight: FontWeight.w600))),
                      DataCell(Text('${n['assigned_patients'] ?? 0}')),
                      DataCell(Text('${n['attended_patients'] ?? 0}')),
                      DataCell(Text('${n['total_visits'] ?? 0}', style: const TextStyle(fontWeight: FontWeight.bold))),
                      DataCell(Text('${n['completed'] ?? 0}', style: const TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.bold))),
                      DataCell(Text('${n['pending'] ?? 0}', style: const TextStyle(color: Color(0xFFD97706), fontWeight: FontWeight.bold))),
                      DataCell(Text('${n['in_progress'] ?? 0}', style: const TextStyle(color: Color(0xFF2563EB)))),
                      DataCell(Text('${n['missed'] ?? 0}', style: const TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.bold))),
                      DataCell(Text('${n['cancelled'] ?? 0}')),
                    ],
                  ),
                )
                .toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildVisitDetailsTab() {
    if (_visits.isEmpty) {
      return const Center(
        child: Text(
          'No home visits found for the selected filters.',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
            columns: const [
              DataColumn(label: Text('Visit #', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Patient Details', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Nurse', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Scheduled', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Actual Check-In', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Actual Check-Out', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Duration', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Nurse Remarks', style: TextStyle(fontWeight: FontWeight.bold))),
            ],
            rows: _visits.map((v) {
              final st = '${v['display_status'] ?? v['status'] ?? 'Scheduled'}';
              final col = _statusColor(st);
              return DataRow(
                cells: [
                  DataCell(Text('${v['visit_number'] ?? '#${v['id']}'}', style: const TextStyle(fontWeight: FontWeight.w600))),
                  DataCell(
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${v['patient_name'] ?? 'Patient'}', style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(
                          '${v['patient_display_id'] ?? ''}${v['patient_phone'] != null && v['patient_phone'].toString().isNotEmpty ? ' • ${v['patient_phone']}' : ''}',
                          style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                  DataCell(Text('${v['nurse_name'] ?? 'Unassigned'}')),
                  DataCell(Text('${_fmtDate(v['scheduled_date'])}\n${v['scheduled_time'] ?? '-'}', style: const TextStyle(fontSize: 12))),
                  DataCell(Text(_fmtDateTime(v['actual_start_at'], v['start_time']))),
                  DataCell(Text(_fmtDateTime(v['actual_end_at'], v['end_time']))),
                  DataCell(Text(_fmtDuration(v['duration_minutes']))),
                  DataCell(
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: col.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        st,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: col,
                        ),
                      ),
                    ),
                  ),
                  DataCell(
                    SizedBox(
                      width: 220,
                      child: Text(
                        (v['nurse_remarks'] ?? '').toString().trim().isNotEmpty
                            ? v['nurse_remarks'].toString()
                            : '-',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}
