import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config/api_config.dart';
import '../services/api_service.dart';
import '../utils/app_theme.dart';
import '../utils/attendance_export.dart';
import '../widgets/custom_dropdown_search.dart';

class PayrollManagementView extends StatefulWidget {
  final bool isMobile;
  const PayrollManagementView({super.key, this.isMobile = false});

  @override
  State<PayrollManagementView> createState() => _PayrollManagementViewState();
}

class _PayrollManagementViewState extends State<PayrollManagementView> {
  int _activeTab = 0; // 0: Payroll, 1: Salaries, 2: OT Approvals, 3: Reports
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
  bool _isLoading = true;
  bool _isBusy = false;
  String? _error;

  String _selectedDepartmentId = 'All';
  String _selectedRoleId = 'All';
  String _searchQuery = '';
  String _reportType = 'monthly';

  Map<String, dynamic> _settings = {};
  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _departments = [];
  List<Map<String, dynamic>> _roles = [];
  List<Map<String, dynamic>> _records = [];
  List<Map<String, dynamic>> _designationSalaries = [];
  List<Map<String, dynamic>> _salaries = [];
  List<Map<String, dynamic>> _otApprovals = [];
  List<Map<String, dynamic>> _reportRows = [];

  String get _baseUrl => ApiEndpoints.baseUrl;
  String get _monthStr => DateFormat('yyyy-MM').format(_selectedMonth);

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        ApiService.get('$_baseUrl/payroll/settings'),
        ApiService.get('$_baseUrl/payroll/records?month=$_monthStr'),
        ApiService.get('$_baseUrl/payroll/designation-salaries'),
        ApiService.get('$_baseUrl/payroll/salaries'),
        ApiService.get('$_baseUrl/payroll/ot-approvals?month=$_monthStr'),
        ApiService.get('$_baseUrl/payroll/reports?month=$_monthStr&report_type=$_reportType'),
        ApiService.get('$_baseUrl/departments'),
        ApiService.get('$_baseUrl/attendance/roles'),
      ]);

      final setBody = ApiService.decodeJsonResponse(results[0]);
      final recBody = ApiService.decodeJsonResponse(results[1]);
      final desigBody = ApiService.decodeJsonResponse(results[2]);
      final salBody = ApiService.decodeJsonResponse(results[3]);
      final otBody = ApiService.decodeJsonResponse(results[4]);
      final repBody = ApiService.decodeJsonResponse(results[5]);
      final depBody = ApiService.decodeJsonResponse(results[6]);
      final roleBody = ApiService.decodeJsonResponse(results[7]);

      if (!mounted) return;
      setState(() {
        _settings = Map<String, dynamic>.from(setBody['data'] ?? {});
        _records = List<Map<String, dynamic>>.from(recBody['data'] ?? []);
        _summary = Map<String, dynamic>.from(recBody['summary'] ?? {});
        _designationSalaries = List<Map<String, dynamic>>.from(desigBody['data'] ?? []);
        _salaries = List<Map<String, dynamic>>.from(salBody['data'] ?? []);
        _otApprovals = List<Map<String, dynamic>>.from(otBody['data'] ?? []);
        _reportRows = List<Map<String, dynamic>>.from(repBody['data'] ?? []);
        _departments = List<Map<String, dynamic>>.from(depBody['data'] ?? []);
        _roles = List<Map<String, dynamic>>.from(roleBody['data'] ?? []);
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

  Future<void> _loadReport() async {
    try {
      String url = '$_baseUrl/payroll/reports?month=$_monthStr&report_type=$_reportType';
      if (_selectedDepartmentId != 'All') {
        url += '&department_id=$_selectedDepartmentId';
      }
      final res = await ApiService.get(url);
      final body = ApiService.decodeJsonResponse(res);
      if (!mounted) return;
      setState(() {
        _reportRows = List<Map<String, dynamic>>.from(body['data'] ?? []);
      });
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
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

  String _fmtCurrency(dynamic val) {
    final numVal = double.tryParse(val?.toString() ?? '0') ?? 0.0;
    return '₹${NumberFormat('#,##0.00').format(numVal)}';
  }

  String _fmtHoursFromMinutes(dynamic mins) {
    final m = int.tryParse(mins?.toString() ?? '0') ?? 0;
    return '${(m / 60).toStringAsFixed(2)} hrs';
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Finalized':
        return const Color(0xFF16A34A);
      case 'Reviewed':
        return const Color(0xFF0284C7);
      case 'Approved':
        return const Color(0xFF16A34A);
      case 'Rejected':
        return const Color(0xFFDC2626);
      default:
        return const Color(0xFFD97706);
    }
  }

  Future<void> _generatePayroll({bool recalculateDraft = false}) async {
    setState(() => _isBusy = true);
    try {
      final res = await ApiService.post('$_baseUrl/payroll/generate', {
        'month': _monthStr,
        'recalculate_draft': recalculateDraft,
      });
      final body = ApiService.decodeJsonResponse(res);
      _showSnack(body['message']?.toString() ?? 'Payroll generated.');
      await _loadAllData();
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _updateRecordStatus(int id, String status) async {
    setState(() => _isBusy = true);
    try {
      final res = await ApiService.put('$_baseUrl/payroll/records/$id/status', {
        'status': status,
      });
      final body = ApiService.decodeJsonResponse(res);
      _showSnack(body['message']?.toString() ?? 'Payroll updated.');
      await _loadAllData();
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _finalizeMonth() async {
    final pendingCount = _records.where((r) => r['status']?.toString() != 'Finalized').length;
    if (pendingCount == 0) {
      _showSnack('All payroll records for ${DateFormat('MMMM yyyy').format(_selectedMonth)} are already Finalized.', isError: true);
      return;
    }

    double sumBasic = 0, sumOt = 0, sumPf = 0, sumLeave = 0, sumNet = 0;
    int draftCount = 0, reviewCount = 0, finalizedCount = 0;
    for (final r in _records) {
      sumBasic += double.tryParse('${r['basic_salary'] ?? 0}') ?? 0;
      sumOt += double.tryParse('${r['ot_amount'] ?? 0}') ?? 0;
      sumPf += double.tryParse('${r['pf_deduction'] ?? 0}') ?? 0;
      sumLeave += double.tryParse('${r['leave_deduction'] ?? 0}') ?? 0;
      sumNet += double.tryParse('${r['net_salary'] ?? 0}') ?? 0;
      final st = r['status']?.toString() ?? 'Draft';
      if (st == 'Finalized') {
        finalizedCount++;
      } else if (st == 'Reviewed') {
        reviewCount++;
      } else {
        draftCount++;
      }
    }

    bool checkedAll = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            'Final Review & Finalize Payroll — ${DateFormat('MMMM yyyy').format(_selectedMonth)}',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          content: SizedBox(
            width: 820,
            height: 460,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(label: Text('Employees: ${_records.length}', style: const TextStyle(fontWeight: FontWeight.bold))),
                    Chip(label: Text('Draft: $draftCount')),
                    Chip(label: Text('Under Review: $reviewCount', style: const TextStyle(color: Color(0xFF0284C7), fontWeight: FontWeight.bold))),
                    Chip(label: Text('Already Finalized: $finalizedCount', style: const TextStyle(color: Color(0xFF16A34A)))),
                    Chip(label: Text('Total Net: ${_fmtCurrency(sumNet)}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryColor))),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Breakdown — Monthly Salary: ${_fmtCurrency(sumBasic)} | OT: +${_fmtCurrency(sumOt)} | PF: -${_fmtCurrency(sumPf)} | Leave: -${_fmtCurrency(sumLeave)}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textSecondaryColor),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: AppTheme.borderColor),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: SingleChildScrollView(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                          columns: const [
                            DataColumn(label: Text('Employee', style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text('Monthly Salary', style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text('OT', style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text('PF', style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text('Leave Ded.', style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text('Net Salary', style: TextStyle(fontWeight: FontWeight.bold))),
                            DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                          ],
                          rows: _records.map((r) {
                            final st = r['status']?.toString() ?? 'Draft';
                            return DataRow(cells: [
                              DataCell(Text('${r['employee_name']}', style: const TextStyle(fontWeight: FontWeight.w600))),
                              DataCell(Text(_fmtCurrency(r['basic_salary']))),
                              DataCell(Text('+${_fmtCurrency(r['ot_amount'])}', style: const TextStyle(color: Color(0xFF16A34A)))),
                              DataCell(Text('-${_fmtCurrency(r['pf_deduction'])}', style: const TextStyle(color: Color(0xFFD97706)))),
                              DataCell(Text('-${_fmtCurrency(r['leave_deduction'])}', style: const TextStyle(color: Color(0xFFDC2626)))),
                              DataCell(Text(_fmtCurrency(r['net_salary']), style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryColor))),
                              DataCell(Text(st == 'Reviewed' ? 'Under Review' : st, style: TextStyle(fontWeight: FontWeight.bold, color: _statusColor(st)))),
                            ]);
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: checkedAll,
                  onChanged: (v) => setD(() => checkedAll = v == true),
                  title: const Text(
                    'I have checked all employees\' monthly payroll records and confirmed the updated breakdown. Locking will prevent ordinary edits.',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
              onPressed: checkedAll ? () => Navigator.pop(ctx, true) : null,
              icon: const Icon(Icons.lock_outline, size: 16),
              label: Text('Confirm & Finalize ($pendingCount)'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    setState(() => _isBusy = true);
    try {
      final res = await ApiService.post('$_baseUrl/payroll/finalize-month', {
        'month': _monthStr,
      });
      final body = ApiService.decodeJsonResponse(res);
      _showSnack(body['message']?.toString() ?? 'Monthly payroll finalized.');
      await _loadAllData();
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _showCorrectPayrollDialog(Map<String, dynamic> rec) async {
    final origBasic = double.tryParse('${rec['basic_salary'] ?? 0}') ?? 0;
    final origPf = double.tryParse('${rec['pf_deduction'] ?? 0}') ?? 0;
    final origOt = double.tryParse('${rec['ot_amount'] ?? 0}') ?? 0;
    final origLeave = double.tryParse('${rec['leave_deduction'] ?? 0}') ?? 0;

    final basicCtrl = TextEditingController(text: origBasic.toStringAsFixed(2));
    final pfCtrl = TextEditingController(text: origPf.toStringAsFixed(2));
    final otCtrl = TextEditingController(text: origOt.toStringAsFixed(2));
    final leaveCtrl = TextEditingController(text: origLeave.toStringAsFixed(2));
    final reasonCtrl = TextEditingController();
    bool saving = false;
    List<Map<String, dynamic>> history = [];
    bool loadedHistory = false;

    await showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setD) {
          if (!loadedHistory) {
            loadedHistory = true;
            ApiService.get('$_baseUrl/payroll/records/${rec['id']}/corrections').then((res) {
              final body = ApiService.decodeJsonResponse(res);
              if (dialogCtx.mounted) {
                setD(() => history = List<Map<String, dynamic>>.from(body['data'] ?? []));
              }
            }).catchError((_) {});
          }
          final b = double.tryParse(basicCtrl.text.trim()) ?? origBasic;
          final p = double.tryParse(pfCtrl.text.trim()) ?? origPf;
          final o = double.tryParse(otCtrl.text.trim()) ?? origOt;
          final l = double.tryParse(leaveCtrl.text.trim()) ?? origLeave;
          final previewNet = (b + o - p - l) < 0 ? 0.0 : (b + o - p - l);

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text('Correct Payroll — ${rec['employee_name']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Month: ${rec['payroll_month']} • Status: ${rec['status'] == 'Reviewed' ? 'Under Review' : rec['status']}',
                      style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: basicCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setD(() {}),
                            decoration: InputDecoration(
                              labelText: 'Monthly Salary (Orig: ${origBasic.toStringAsFixed(2)})',
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: otCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setD(() {}),
                            decoration: InputDecoration(
                              labelText: 'OT Amount (Orig: ${origOt.toStringAsFixed(2)})',
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: pfCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setD(() {}),
                            decoration: InputDecoration(
                              labelText: 'PF Deduction (Orig: ${origPf.toStringAsFixed(2)})',
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: leaveCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setD(() {}),
                            decoration: InputDecoration(
                              labelText: 'Leave Deduction (Orig: ${origLeave.toStringAsFixed(2)})',
                              border: const OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F9FF),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFBAE6FD)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Recalculated Net Salary:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          Text(_fmtCurrency(previewNet), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppTheme.primaryColor)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: reasonCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Correction Reason (Mandatory)',
                        hintText: 'Enter reason for salary/deduction correction...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (history.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      const Text('Correction Audit Trail', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                      const SizedBox(height: 6),
                      ...history.take(5).map((h) => Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppTheme.borderColor),
                            ),
                            child: Text(
                              '${h['correction_type']} by ${h['admin_name'] ?? 'Admin'} • Net: ${_fmtCurrency(h['original_net_salary'])} → ${_fmtCurrency(h['corrected_net_salary'])}\nReason: ${h['reason']}',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          )),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: saving ? null : () => Navigator.pop(dialogCtx), child: const Text('Cancel')),
              ElevatedButton(
                style: AppTheme.primaryButton,
                onPressed: saving
                    ? null
                    : () async {
                        if (reasonCtrl.text.trim().isEmpty) {
                          _showSnack('Correction reason is required.', isError: true);
                          return;
                        }
                        setD(() => saving = true);
                        try {
                          await ApiService.put('$_baseUrl/payroll/records/${rec['id']}/correct', {
                            'basic_salary': double.tryParse(basicCtrl.text.trim()) ?? origBasic,
                            'pf_deduction': double.tryParse(pfCtrl.text.trim()) ?? origPf,
                            'ot_amount': double.tryParse(otCtrl.text.trim()) ?? origOt,
                            'leave_deduction': double.tryParse(leaveCtrl.text.trim()) ?? origLeave,
                            'reason': reasonCtrl.text.trim(),
                          });
                          if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                          _showSnack('Payroll corrected and Net Salary recalculated.');
                          await _loadAllData();
                        } catch (e) {
                          setD(() => saving = false);
                          _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
                        }
                      },
                child: Text(saving ? 'Saving...' : 'Save Correction'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showReopenPayrollDialog(Map<String, dynamic> rec) async {
    final reasonCtrl = TextEditingController();
    bool saving = false;
    await showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text('Authorized Reopen — ${rec['employee_name']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15.5)),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'This payroll record is Finalized and locked. Reopening moves it back to Under Review with an audit trail entry.',
                  style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Authorization Reason (Mandatory)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dialogCtx), child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD97706), foregroundColor: Colors.white),
              onPressed: saving
                  ? null
                  : () async {
                      if (reasonCtrl.text.trim().isEmpty) {
                        _showSnack('Reason is required to reopen a Finalized payroll.', isError: true);
                        return;
                      }
                      setD(() => saving = true);
                      try {
                        await ApiService.post('$_baseUrl/payroll/records/${rec['id']}/reopen', {
                          'reason': reasonCtrl.text.trim(),
                        });
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        _showSnack('Payroll reopened to Under Review.');
                        await _loadAllData();
                      } catch (e) {
                        setD(() => saving = false);
                        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
                      }
                    },
              child: Text(saving ? 'Reopening...' : 'Authorize & Reopen'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showSettingsDialog() async {
    bool pfEnabled = _settings['pf_enabled'] != false;
    bool applyCeiling = _settings['apply_pf_ceiling'] == true;
    final pfPercentCtrl = TextEditingController(text: '${_settings['employee_pf_percent'] ?? 12.00}');
    final employerPfPercentCtrl = TextEditingController(text: '${_settings['employer_pf_percent'] ?? 12.00}');
    final pfCeilingCtrl = TextEditingController(text: '${_settings['pf_wage_ceiling'] ?? 15000.00}');
    final otMultCtrl = TextEditingController(text: '${_settings['ot_rate_multiplier'] ?? 2.00}');
    final defaultOtCtrl = TextEditingController(text: '${_settings['default_ot_hourly_rate'] ?? 0.00}');
    final workDaysCtrl = TextEditingController(text: '${_settings['standard_working_days_per_month'] ?? 26}');
    final hoursDayCtrl = TextEditingController(text: '${_settings['standard_hours_per_day'] ?? 8.00}');
    final reviewDayCtrl = TextEditingController(text: '${_settings['review_day_of_month'] ?? 28}');
    final finalDayCtrl = TextEditingController(text: '${_settings['finalization_day_of_month'] ?? 30}');
    final paidLeaveCtrl = TextEditingController(
      text: _settings['paid_leave_types']?.toString() ?? 'Casual Leave,Sick Leave,Earned Leave,Paid Leave,Maternity Leave',
    );
    bool saving = false;

    await showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Payroll Policy & Statutory Settings', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Enable Employee PF Deduction', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                    value: pfEnabled,
                    onChanged: (v) => setD(() => pfEnabled = v),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: pfPercentCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Employee PF (%)', border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: employerPfPercentCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Employer PF (%)', border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: pfCeilingCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'PF Wage Ceiling (₹)', border: OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Apply EPF ₹15,000 Wage Ceiling', style: TextStyle(fontSize: 13)),
                    value: applyCeiling,
                    onChanged: (v) => setD(() => applyCeiling = v),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: otMultCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'OT Multiplier (e.g. 2x)', border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: defaultOtCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Default OT Rate/hr (0=auto)', border: OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: workDaysCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Salary Divisor (Days / Month)', border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: hoursDayCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Standard Hours / Day', border: OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: reviewDayCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Monthly Review Day (1-31)', border: OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: finalDayCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Monthly Finalization Day (1-31)', border: OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: paidLeaveCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Paid Leave Types (comma-separated)',
                      hintText: 'Casual Leave,Sick Leave,Earned Leave',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dialogCtx), child: const Text('Cancel')),
            ElevatedButton(
              style: AppTheme.primaryButton,
              onPressed: saving
                  ? null
                  : () async {
                      setD(() => saving = true);
                      try {
                        await ApiService.put('$_baseUrl/payroll/settings', {
                          'pf_enabled': pfEnabled,
                          'employee_pf_percent': double.tryParse(pfPercentCtrl.text.trim()) ?? 12.0,
                          'employer_pf_percent': double.tryParse(employerPfPercentCtrl.text.trim()) ?? 12.0,
                          'pf_wage_ceiling': double.tryParse(pfCeilingCtrl.text.trim()) ?? 15000.0,
                          'apply_pf_ceiling': applyCeiling,
                          'ot_rate_multiplier': double.tryParse(otMultCtrl.text.trim()) ?? 2.0,
                          'default_ot_hourly_rate': double.tryParse(defaultOtCtrl.text.trim()) ?? 0.0,
                          'standard_working_days_per_month': int.tryParse(workDaysCtrl.text.trim()) ?? 26,
                          'standard_hours_per_day': double.tryParse(hoursDayCtrl.text.trim()) ?? 8.0,
                          'review_day_of_month': int.tryParse(reviewDayCtrl.text.trim()) ?? 28,
                          'finalization_day_of_month': int.tryParse(finalDayCtrl.text.trim()) ?? 30,
                          'paid_leave_types': paidLeaveCtrl.text.trim(),
                        });
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        _showSnack('Payroll policy settings updated.');
                        await _loadAllData();
                      } catch (e) {
                        setD(() => saving = false);
                        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Settings'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditDesignationSalaryDialog(Map<String, dynamic> desig) async {
    final basicCtrl = TextEditingController(text: '${desig['default_basic_salary'] ?? 0}');
    final customPfCtrl = TextEditingController(text: desig['custom_pf_percent']?.toString() ?? '');
    final otRateCtrl = TextEditingController(text: '${desig['ot_hourly_rate'] ?? 0}');
    final reasonCtrl = TextEditingController();
    bool pfApplicable = desig['pf_applicable'] != false;
    bool saving = false;

    await showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text('Designation Default: ${desig['designation_name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Applies automatically to all employees in this designation without an individual salary override.',
                    style: TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: basicCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Default Monthly Salary (₹)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('PF Applicable', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                    value: pfApplicable,
                    onChanged: (v) => setD(() => pfApplicable = v),
                  ),
                  TextField(
                    controller: customPfCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Custom PF % (blank = policy default)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: otRateCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'OT Hourly Rate ₹ (0 = auto from Monthly)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: reasonCtrl,
                    decoration: InputDecoration(label: AppTheme.requiredLabel('Reason for Change *'), border: const OutlineInputBorder()),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dialogCtx), child: const Text('Cancel')),
            ElevatedButton(
              style: AppTheme.primaryButton,
              onPressed: saving
                  ? null
                  : () async {
                      final basic = double.tryParse(basicCtrl.text.trim());
                      if (basic == null || basic < 0) {
                        _showSnack('Enter a valid non-negative Monthly Salary.', isError: true);
                        return;
                      }
                      if (reasonCtrl.text.trim().isEmpty) {
                        _showSnack('Reason for change is mandatory.', isError: true);
                        return;
                      }
                      setD(() => saving = true);
                      try {
                        await ApiService.put('$_baseUrl/payroll/designation-salaries', {
                          'role_id': desig['role_id'],
                          'designation_name': desig['designation_name'],
                          'default_basic_salary': basic,
                          'pf_applicable': pfApplicable,
                          'custom_pf_percent': customPfCtrl.text.trim().isEmpty ? null : double.tryParse(customPfCtrl.text.trim()),
                          'ot_hourly_rate': double.tryParse(otRateCtrl.text.trim()) ?? 0,
                          'effective_date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
                          'reason': reasonCtrl.text.trim(),
                        });
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        _showSnack('Designation default salary updated.');
                        await _loadAllData();
                      } catch (e) {
                        setD(() => saving = false);
                        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Default'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditSalaryDialog(Map<String, dynamic> emp) async {
    final basicCtrl = TextEditingController(text: '${emp['basic_salary'] ?? 0}');
    final customPfCtrl = TextEditingController(text: emp['custom_pf_percent']?.toString() ?? '');
    final otRateCtrl = TextEditingController(text: '${emp['ot_hourly_rate'] ?? 0}');
    final reasonCtrl = TextEditingController();
    bool pfApplicable = emp['pf_applicable'] != false;
    bool saving = false;

    await showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text('Individual Salary: ${emp['employee_name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${emp['staff_unique_id'] ?? 'EMP-${emp['employee_id']}'} • ${emp['department_name'] ?? 'General'} • ${emp['role_name'] ?? 'Staff'}',
                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Designation Default: ${_fmtCurrency(emp['designation_basic_salary'] ?? 0)}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.primaryColor),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: basicCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Individual Monthly Salary (₹)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('PF Applicable', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                    value: pfApplicable,
                    onChanged: (v) => setD(() => pfApplicable = v),
                  ),
                  TextField(
                    controller: customPfCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Custom PF % (blank = policy default)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: otRateCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'OT Hourly Rate ₹ (0 = auto from Monthly)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: reasonCtrl,
                    decoration: InputDecoration(label: AppTheme.requiredLabel('Reason for Change *'), border: const OutlineInputBorder()),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dialogCtx), child: const Text('Cancel')),
            ElevatedButton(
              style: AppTheme.primaryButton,
              onPressed: saving
                  ? null
                  : () async {
                      final basic = double.tryParse(basicCtrl.text.trim());
                      if (basic == null || basic < 0) {
                        _showSnack('Enter a valid non-negative Monthly Salary.', isError: true);
                        return;
                      }
                      if (reasonCtrl.text.trim().isEmpty) {
                        _showSnack('Reason for salary change is mandatory.', isError: true);
                        return;
                      }
                      setD(() => saving = true);
                      try {
                        await ApiService.put('$_baseUrl/payroll/salaries/${emp['employee_id']}', {
                          'basic_salary': basic,
                          'pf_applicable': pfApplicable,
                          'custom_pf_percent': customPfCtrl.text.trim().isEmpty ? null : double.tryParse(customPfCtrl.text.trim()),
                          'ot_hourly_rate': double.tryParse(otRateCtrl.text.trim()) ?? 0,
                          'effective_date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
                          'reason': reasonCtrl.text.trim(),
                        });
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        _showSnack('Individual salary updated.');
                        await _loadAllData();
                      } catch (e) {
                        setD(() => saving = false);
                        _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Individual Salary'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _revertToDefaultSalary(Map<String, dynamic> emp) async {
    setState(() => _isBusy = true);
    try {
      await ApiService.delete('$_baseUrl/payroll/salaries/${emp['employee_id']}?reason=Reverted+to+Designation+Default');
      _showSnack('${emp['employee_name']} reverted to Designation Default.');
      await _loadAllData();
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _showOtApprovalDialog(Map<String, dynamic> row) async {
    final otMinsCtrl = TextEditingController(text: '${row['approved_ot_minutes'] ?? row['raw_ot_minutes'] ?? 0}');
    final remarksCtrl = TextEditingController(text: row['remarks']?.toString() ?? '');
    bool saving = false;

    await showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: Text('Approve OT: ${row['employee_name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Recorded Attendance OT: ${_fmtHoursFromMinutes(row['raw_ot_minutes'])} (${row['raw_ot_minutes']} mins)\nOT Hourly Rate: ${_fmtCurrency(row['effective_ot_rate'])}/hr',
                  style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: otMinsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Approved OT Minutes', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: remarksCtrl,
                  decoration: const InputDecoration(labelText: 'Remarks (optional)', border: OutlineInputBorder()),
                ),
              ],
            ),
          ),
          actions: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
                    onPressed: saving ? null : () => Navigator.pop(dialogCtx),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                    onPressed: saving
                        ? null
                        : () async {
                            setD(() => saving = true);
                            try {
                              await ApiService.put('$_baseUrl/payroll/ot-approvals/${row['employee_id']}', {
                                'month': _monthStr,
                                'approved_ot_minutes': 0,
                                'status': 'Rejected',
                                'remarks': remarksCtrl.text.trim(),
                              });
                              if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                              _showSnack('OT rejected.');
                              await _loadAllData();
                            } catch (e) {
                              setD(() => saving = false);
                              _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
                            }
                          },
                    child: const Text('Reject', style: TextStyle(color: Color(0xFFDC2626))),
                  ),
                  const SizedBox(width: 6),
                  ElevatedButton(
                    style: AppTheme.primaryButton.copyWith(
                      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
                    ),
                    onPressed: saving
                        ? null
                        : () async {
                            setD(() => saving = true);
                            try {
                              await ApiService.put('$_baseUrl/payroll/ot-approvals/${row['employee_id']}', {
                                'month': _monthStr,
                                'approved_ot_minutes': int.tryParse(otMinsCtrl.text.trim()) ?? 0,
                                'status': 'Approved',
                                'remarks': remarksCtrl.text.trim(),
                              });
                              if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                              _showSnack('OT approved.');
                              await _loadAllData();
                            } catch (e) {
                              setD(() => saving = false);
                              _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
                            }
                          },
                    child: Text(saving ? 'Saving...' : 'Approve'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _updatePaymentStatus(int id, String paymentStatus) async {
    setState(() => _isBusy = true);
    try {
      final res = await ApiService.put('$_baseUrl/payroll/records/$id/payment', {
        'payment_status': paymentStatus,
      });
      final body = ApiService.decodeJsonResponse(res);
      _showSnack(body['message']?.toString() ?? 'Payment status updated.');
      await _loadAllData();
    } catch (e) {
      _showSnack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showSalarySlipDialog(Map<String, dynamic> rec) {
    if (rec['status']?.toString() != 'Finalized') {
      _showSnack('Salary slip can be generated only after Admin finalizes payroll.', isError: true);
      return;
    }
    final monthLabel = DateFormat('MMMM yyyy').format(_selectedMonth);
    final hospitalName = rec['hospital_name']?.toString() ?? 'Sri Ponni Medical Centre';
    final payStatus = rec['payment_status']?.toString() ?? 'Pending';
    final rawPayDate = rec['payment_date']?.toString();
    final payDateStr = (rawPayDate != null && DateTime.tryParse(rawPayDate) != null)
        ? DateFormat('dd MMM yyyy').format(DateTime.parse(rawPayDate))
        : '--';
    final presentDays = '${rec['present_days'] ?? 0}';
    final paidLeave = '${rec['paid_leave_days'] ?? 0} days';
    final unpaidLeave = '${rec['unpaid_leave_days'] ?? 0} days';
    final otHours = _fmtHoursFromMinutes(rec['approved_ot_minutes']);

    void triggerPrintOrPdf() {
      printSalarySlipPdf(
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
        monthlySalary: _fmtCurrency(rec['basic_salary']),
        otAmount: '+ ${_fmtCurrency(rec['ot_amount'])}',
        employeePf: '- ${_fmtCurrency(rec['pf_deduction'])}',
        leaveDeduction: '- ${_fmtCurrency(rec['leave_deduction'])}',
        netSalary: _fmtCurrency(rec['net_salary']),
        paymentDate: payDateStr,
        paymentStatus: payStatus,
        payrollStatus: '${rec['status'] ?? 'Finalized'}',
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
                _slipRow('Employee Name', '${rec['employee_name'] ?? ''}'),
                _slipRow('Employee ID', '${rec['employee_unique_id'] ?? ''}'),
                _slipRow('Department', '${rec['department_name'] ?? 'General'}'),
                _slipRow('Designation', '${rec['role_name'] ?? 'Staff'}'),
                _slipRow('Salary Month', monthLabel),
                const Divider(height: 18),
                const Text('Attendance Details', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primaryColor)),
                const SizedBox(height: 4),
                _slipRow('Present Days', presentDays),
                _slipRow('Paid Leave', paidLeave),
                _slipRow('Unpaid Leave', unpaidLeave),
                _slipRow('Approved OT Hours', otHours),
                const Divider(height: 18),
                const Text('Salary Details — Earnings', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF16A34A))),
                const SizedBox(height: 4),
                _slipRow('Fixed Monthly Salary', _fmtCurrency(rec['basic_salary']), isBold: true),
                _slipRow('Approved OT Amount', '+ ${_fmtCurrency(rec['ot_amount'])}', color: const Color(0xFF16A34A)),
                const SizedBox(height: 8),
                const Text('Salary Details — Deductions', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFDC2626))),
                const SizedBox(height: 4),
                _slipRow('Employee PF (${rec['pf_percent']}%)', '- ${_fmtCurrency(rec['pf_deduction'])}', color: const Color(0xFFDC2626)),
                _slipRow('Unpaid Leave Deduction', '- ${_fmtCurrency(rec['leave_deduction'])}', color: const Color(0xFFDC2626)),
                const Divider(height: 18),
                _slipRow('Net Salary Payable', _fmtCurrency(rec['net_salary']), isBold: true, color: AppTheme.primaryColor),
                const Divider(height: 18),
                const Text('Payment Details', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primaryColor)),
                const SizedBox(height: 4),
                _slipRow('Payroll Status', '${rec['status'] ?? 'Finalized'}', color: const Color(0xFF16A34A), isBold: true),
                _slipRow('Payment Status', payStatus, color: payStatus == 'Paid' ? const Color(0xFF16A34A) : const Color(0xFFD97706), isBold: true),
                _slipRow('Payment Date', payDateStr),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          OutlinedButton.icon(
            onPressed: triggerPrintOrPdf,
            icon: const Icon(Icons.print_outlined, size: 16),
            label: const Text('Print'),
          ),
          ElevatedButton.icon(
            style: AppTheme.primaryButton,
            onPressed: triggerPrintOrPdf,
            icon: const Icon(Icons.download_outlined, size: 16),
            label: const Text('Download PDF'),
          ),
        ],
      ),
    );
  }

  Widget _slipRow(String label, String value, {bool isBold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 13, fontWeight: isBold ? FontWeight.bold : FontWeight.w500))),
          Text(value, style: TextStyle(fontSize: 13.5, fontWeight: isBold ? FontWeight.bold : FontWeight.w600, color: color)),
        ],
      ),
    );
  }

  ({List<String> headers, List<List<String>> rows}) _buildReportExportData() {
    if (_reportType == 'department') {
      return (
        headers: ['Department', 'Employees', 'Monthly Salary', 'Approved OT', 'OT Amount', 'PF Deduction', 'Unpaid Leave (d)', 'Leave Deduction', 'Net Salary'],
        rows: _reportRows.map((r) => [
          r['department_name']?.toString() ?? 'General',
          '${r['employee_count'] ?? 0}',
          _fmtCurrency(r['total_basic']),
          _fmtHoursFromMinutes(r['total_ot_minutes']),
          _fmtCurrency(r['total_ot_amount']),
          _fmtCurrency(r['total_pf']),
          '${r['total_unpaid_leave_days'] ?? 0}',
          _fmtCurrency(r['total_leave_deduction']),
          _fmtCurrency(r['total_net_salary']),
        ]).toList(),
      );
    }
    if (_reportType == 'pf') {
      return (
        headers: ['Employee ID', 'Name', 'Department', 'Monthly Salary', 'PF %', 'PF Deduction'],
        rows: _reportRows.map((r) => [
          r['employee_unique_id']?.toString() ?? '',
          r['employee_name']?.toString() ?? '',
          r['department_name']?.toString() ?? 'General',
          _fmtCurrency(r['basic_salary']),
          '${r['pf_percent'] ?? 0}%',
          _fmtCurrency(r['pf_deduction']),
        ]).toList(),
      );
    }
    if (_reportType == 'ot') {
      return (
        headers: ['Employee ID', 'Name', 'Department', 'Raw OT', 'Approved OT', 'OT Rate/hr', 'OT Amount'],
        rows: _reportRows.map((r) => [
          r['employee_unique_id']?.toString() ?? '',
          r['employee_name']?.toString() ?? '',
          r['department_name']?.toString() ?? 'General',
          _fmtHoursFromMinutes(r['raw_ot_minutes']),
          _fmtHoursFromMinutes(r['approved_ot_minutes']),
          _fmtCurrency(r['ot_hourly_rate']),
          _fmtCurrency(r['ot_amount']),
        ]).toList(),
      );
    }
    if (_reportType == 'leave') {
      return (
        headers: ['Employee ID', 'Name', 'Department', 'Monthly Salary', 'Paid Leave (d)', 'Unpaid Leave (d)', 'Leave Deduction'],
        rows: _reportRows.map((r) => [
          r['employee_unique_id']?.toString() ?? '',
          r['employee_name']?.toString() ?? '',
          r['department_name']?.toString() ?? 'General',
          _fmtCurrency(r['basic_salary']),
          '${r['paid_leave_days'] ?? 0}',
          '${r['unpaid_leave_days'] ?? 0}',
          _fmtCurrency(r['leave_deduction']),
        ]).toList(),
      );
    }
    return (
      headers: ['Employee ID', 'Name', 'Department', 'Monthly Salary', 'Approved OT', 'OT Amount', 'PF Deduction', 'Leave Deduction', 'Net Salary', 'Status'],
      rows: _reportRows.map((r) => [
        r['employee_unique_id']?.toString() ?? '',
        r['employee_name']?.toString() ?? '',
        r['department_name']?.toString() ?? 'General',
        _fmtCurrency(r['basic_salary']),
        _fmtHoursFromMinutes(r['approved_ot_minutes']),
        _fmtCurrency(r['ot_amount']),
        _fmtCurrency(r['pf_deduction']),
        _fmtCurrency(r['leave_deduction']),
        _fmtCurrency(r['net_salary']),
        r['status']?.toString() ?? 'Draft',
      ]).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pad = widget.isMobile ? 16.0 : 24.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(pad, 20, pad, 12),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.payments_outlined, color: AppTheme.primaryColor, size: 24),
                      ),
                      const SizedBox(width: 12),
                      const Flexible(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Payroll Management', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                            Text(
                              'Monthly Salary, PF, Approved OT, Leave Deductions & Net Salary',
                              style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'Previous Month',
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
                        padding: EdgeInsets.zero,
                        onPressed: () {
                          setState(() => _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1, 1));
                          _loadAllData();
                        },
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.borderColor),
                        ),
                        child: Text(DateFormat('MMM yyyy').format(_selectedMonth), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      ),
                      IconButton(
                        tooltip: 'Next Month',
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 36),
                        padding: EdgeInsets.zero,
                        onPressed: () {
                          setState(() => _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 1));
                          _loadAllData();
                        },
                        icon: const Icon(Icons.chevron_right),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          minimumSize: const Size(0, 36),
                        ),
                        onPressed: _showSettingsDialog,
                        icon: const Icon(Icons.tune_outlined, size: 16),
                        label: const Text('Policy Settings', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Refresh',
                        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                        padding: EdgeInsets.zero,
                        onPressed: _isLoading ? null : _loadAllData,
                        icon: const Icon(Icons.refresh_rounded, color: AppTheme.primaryColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(pad, 0, pad, 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              const reportMap = <String, String>{
                'monthly': 'Monthly Salary Report',
                'department': 'Department-wise Payroll',
                'pf': 'PF Deduction Report',
                'ot': 'OT Hours & Payment Report',
                'leave': 'Leave Deduction Report',
              };
              final deptMap = <String, String>{
                'All': 'All Departments',
                for (final d in _departments) '${d['id']}': '${d['name'] ?? ''}',
              };
              final exportData = _activeTab == 3 ? _buildReportExportData() : null;
              final isCompact = widget.isMobile || constraints.maxWidth < 900;

              final tabsRow = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildTab(0, Icons.calculate_outlined, 'Monthly Payroll (${_records.length})'),
                  const SizedBox(width: 6),
                  _buildTab(1, Icons.account_balance_wallet_outlined, 'Salary Configuration (${_salaries.length})'),
                  const SizedBox(width: 6),
                  _buildTab(2, Icons.more_time_outlined, 'OT Approvals'),
                  const SizedBox(width: 6),
                  _buildTab(3, Icons.assessment_outlined, 'Reports & Export'),
                ],
              );

              List<Widget> reportControls({required bool compact}) {
                if (exportData == null) return const [];
                final halfWidth = compact ? ((constraints.maxWidth - 8) / 2).clamp(145.0, 260.0) : 175.0;
                final deptWidth = compact ? ((constraints.maxWidth - 8) / 2).clamp(145.0, 260.0) : 155.0;
                return [
                  SizedBox(
                    width: halfWidth,
                    child: CustomDropdownSearch(
                      label: '',
                      hint: 'Select Report',
                      height: 36,
                      hintFontSize: 12,
                      menuWidth: 230,
                      dropdownMap: reportMap,
                      value: _reportType,
                      onChanged: (v) {
                        setState(() => _reportType = v ?? 'monthly');
                        _loadReport();
                      },
                    ),
                  ),
                  SizedBox(
                    width: deptWidth,
                    child: CustomDropdownSearch(
                      label: '',
                      hint: 'All Departments',
                      height: 36,
                      hintFontSize: 12,
                      menuWidth: 220,
                      dropdownMap: deptMap,
                      value: _selectedDepartmentId,
                      onChanged: (v) {
                        setState(() => _selectedDepartmentId = v ?? 'All');
                        _loadReport();
                      },
                    ),
                  ),
                  SizedBox(
                    height: 36,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF16A34A),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      onPressed: exportData.rows.isEmpty
                          ? null
                          : () => exportAttendanceCsv(
                                context: context,
                                filename: 'payroll_${_reportType}_$_monthStr',
                                headers: exportData.headers,
                                rows: exportData.rows,
                              ),
                      icon: const Icon(Icons.table_view_outlined, size: 15),
                      label: const Text('Export Excel'),
                    ),
                  ),
                  SizedBox(
                    height: 36,
                    child: ElevatedButton.icon(
                      style: AppTheme.primaryButton.copyWith(
                        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10)),
                        textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                      onPressed: exportData.rows.isEmpty
                          ? null
                          : () => printAttendancePdf(
                                context: context,
                                title: 'Payroll Report (${_reportType.toUpperCase()})',
                                subtitle: 'Month: ${DateFormat('MMMM yyyy').format(_selectedMonth)}',
                                headers: exportData.headers,
                                rows: exportData.rows,
                              ),
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 15),
                      label: const Text('Print / PDF'),
                    ),
                  ),
                ];
              }

              if (isCompact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: tabsRow,
                    ),
                    if (_activeTab == 3 && exportData != null) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: reportControls(compact: true),
                      ),
                    ],
                  ],
                );
              }

              final controls = reportControls(compact: false);
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      tabsRow,
                      if (_activeTab == 3 && controls.isNotEmpty) ...[
                        const SizedBox(width: 12),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            controls[0],
                            const SizedBox(width: 8),
                            controls[1],
                            const SizedBox(width: 8),
                            controls[2],
                            const SizedBox(width: 8),
                            controls[3],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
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
                      ? _buildPayrollTab(pad)
                      : _activeTab == 1
                          ? _buildSalariesTab(pad)
                          : _activeTab == 2
                              ? _buildOtTab(pad)
                              : _buildReportsTab(pad),
        ),
      ],
    );
  }

  Widget _buildTab(int idx, IconData icon, String label) {
    final active = _activeTab == idx;
    return InkWell(
      onTap: () => setState(() => _activeTab = idx),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: active ? Colors.white : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: active ? AppTheme.primaryColor : AppTheme.borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: active ? AppTheme.primaryColor : AppTheme.textSecondaryColor),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 12, fontWeight: active ? FontWeight.bold : FontWeight.w600, color: active ? AppTheme.primaryColor : AppTheme.textSecondaryColor)),
          ],
        ),
      ),
    );
  }

  Widget _buildPayrollTab(double pad) {
    final kpis = [
      ('Total Monthly Salary', _fmtCurrency(_summary['total_basic']), AppTheme.primaryColor),
      ('Approved OT', _fmtCurrency(_summary['total_ot']), const Color(0xFF16A34A)),
      ('PF Deduction', _fmtCurrency(_summary['total_pf']), const Color(0xFFD97706)),
      ('Leave Deduction', _fmtCurrency(_summary['total_leave_deduction']), const Color(0xFFDC2626)),
      ('Total Net Salary', _fmtCurrency(_summary['total_net']), const Color(0xFF065D96)),
    ];

    final filtered = _records.where((r) {
      if (_selectedDepartmentId != 'All' && r['department_id']?.toString() != _selectedDepartmentId) return false;
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final name = (r['employee_name'] ?? '').toString().toLowerCase();
        final uid = (r['employee_unique_id'] ?? '').toString().toLowerCase();
        if (!name.contains(q) && !uid.contains(q)) return false;
      }
      return true;
    }).toList();

    final deptMap = <String, String>{
      'All': 'All Departments',
      for (final d in _departments) '${d['id']}': '${d['name'] ?? ''}',
    };

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(pad, 0, pad, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (ctx, box) {
              final cols = box.maxWidth >= 1000 ? 5 : (box.maxWidth >= 600 ? 3 : 2);
              final itemW = (box.maxWidth - (cols - 1) * 12) / cols;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: kpis
                    .map((k) => SizedBox(
                          width: itemW,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppTheme.borderColor)),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(k.$1, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.textSecondaryColor)),
                                const SizedBox(height: 6),
                                Text(k.$2, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: k.$3), overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          ),
                        ))
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Workflow: Attendance & Leave → Calculation → Review → Correction → Final Review → Finalize → Salary Slip',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.textSecondaryColor),
                ),
                Text(
                  'Schedule: Review Day ${_settings['review_day_of_month'] ?? 28} • Finalization Day ${_settings['finalization_day_of_month'] ?? 30}',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppTheme.borderColor)),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 220,
                    height: 40,
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Search employee...',
                        hintStyle: const TextStyle(fontSize: 12.5),
                        prefixIcon: const Icon(Icons.search, size: 18),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onChanged: (v) => setState(() => _searchQuery = v),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 200,
                    child: CustomDropdownSearch(
                      label: '',
                      hint: 'All Departments',
                      height: 40,
                      hintFontSize: 12.5,
                      dropdownMap: deptMap,
                      value: _selectedDepartmentId,
                      onChanged: (v) => setState(() => _selectedDepartmentId = v ?? 'All'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 40,
                    child: ElevatedButton.icon(
                      style: AppTheme.primaryButton,
                      onPressed: _isBusy ? null : () => _generatePayroll(recalculateDraft: false),
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('Generate Payroll'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 40,
                    child: OutlinedButton.icon(
                      onPressed: _isBusy ? null : () => _generatePayroll(recalculateDraft: true),
                      icon: const Icon(Icons.sync_outlined, size: 16),
                      label: const Text('Recalculate Drafts'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 40,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
                      onPressed: (_isBusy || _records.isEmpty) ? null : _finalizeMonth,
                      icon: const Icon(Icons.lock_outline, size: 16),
                      label: const Text('Final Review & Finalize'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppTheme.borderColor)),
            child: filtered.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: Text('No payroll records for this month. Click "Generate Payroll" to calculate salaries.')),
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                      columns: const [
                        DataColumn(label: Text('Employee', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Department', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Monthly Salary', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Approved OT', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('PF Deduction', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Leave Deduction', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Net Salary', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(label: Text('Actions', style: TextStyle(fontWeight: FontWeight.bold))),
                      ],
                      rows: filtered.map((r) {
                        final status = r['status']?.toString() ?? 'Draft';
                        return DataRow(
                          cells: [
                            DataCell(Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('${r['employee_name']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                                Text('${r['employee_unique_id'] ?? ''} • ${r['role_name'] ?? ''}', style: const TextStyle(fontSize: 11, color: AppTheme.textSecondaryColor)),
                              ],
                            )),
                            DataCell(Text('${r['department_name'] ?? 'General'}')),
                            DataCell(Text(_fmtCurrency(r['basic_salary']), style: const TextStyle(fontWeight: FontWeight.w600))),
                            DataCell(Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('+ ${_fmtCurrency(r['ot_amount'])}', style: const TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.bold)),
                                Text(_fmtHoursFromMinutes(r['approved_ot_minutes']), style: const TextStyle(fontSize: 11, color: AppTheme.textSecondaryColor)),
                              ],
                            )),
                            DataCell(Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('- ${_fmtCurrency(r['pf_deduction'])}', style: const TextStyle(color: Color(0xFFD97706), fontWeight: FontWeight.w600)),
                                Text('Er: ${_fmtCurrency(r['employer_pf_contribution'] ?? 0)}', style: const TextStyle(fontSize: 11, color: AppTheme.textSecondaryColor)),
                              ],
                            )),
                            DataCell(Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('- ${_fmtCurrency(r['leave_deduction'])}', style: const TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w600)),
                                Text('P:${r['paid_leave_days'] ?? 0}d / U:${r['unpaid_leave_days'] ?? 0}d', style: const TextStyle(fontSize: 11, color: AppTheme.textSecondaryColor)),
                              ],
                            )),
                            DataCell(Text(_fmtCurrency(r['net_salary']), style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.primaryColor))),
                            DataCell(Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(color: _statusColor(status).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                              child: Text(status == 'Reviewed' ? 'Under Review' : status, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: _statusColor(status))),
                            )),
                            DataCell(PopupMenuButton<String>(
                              icon: const Icon(Icons.more_vert, size: 20, color: AppTheme.textSecondaryColor),
                              tooltip: 'Actions',
                              onSelected: (val) {
                                if (val == 'correct' && !_isBusy) {
                                  _showCorrectPayrollDialog(r);
                                } else if (val == 'review' && !_isBusy) {
                                  _updateRecordStatus(r['id'] as int, 'Reviewed');
                                } else if (val == 'finalize' && !_isBusy) {
                                  _updateRecordStatus(r['id'] as int, 'Finalized');
                                } else if (val == 'reopen' && !_isBusy) {
                                  _showReopenPayrollDialog(r);
                                } else if (val == 'mark_paid' && !_isBusy) {
                                  _updatePaymentStatus(r['id'] as int, 'Paid');
                                } else if (val == 'mark_pending' && !_isBusy) {
                                  _updatePaymentStatus(r['id'] as int, 'Pending');
                                } else if (val == 'slip') {
                                  _showSalarySlipDialog(r);
                                }
                              },
                              itemBuilder: (ctx) => [
                                if (status != 'Finalized')
                                  const PopupMenuItem(
                                    value: 'correct',
                                    child: Row(
                                      children: [
                                        Icon(Icons.edit_note_outlined, size: 18, color: AppTheme.primaryColor),
                                        SizedBox(width: 8),
                                        Text('Correct / Adjust'),
                                      ],
                                    ),
                                  ),
                                if (status == 'Draft')
                                  const PopupMenuItem(
                                    value: 'review',
                                    child: Row(
                                      children: [
                                        Icon(Icons.rate_review_outlined, size: 17, color: Color(0xFF0284C7)),
                                        SizedBox(width: 8),
                                        Text('Mark Under Review'),
                                      ],
                                    ),
                                  ),
                                if (status != 'Finalized')
                                  const PopupMenuItem(
                                    value: 'finalize',
                                    child: Row(
                                      children: [
                                        Icon(Icons.lock_outline, size: 17, color: Color(0xFF16A34A)),
                                        SizedBox(width: 8),
                                        Text('Finalize'),
                                      ],
                                    ),
                                  ),
                                if (status == 'Finalized') ...[
                                  PopupMenuItem(
                                    value: (r['payment_status'] == 'Paid') ? 'mark_pending' : 'mark_paid',
                                    child: Row(
                                      children: [
                                        Icon(
                                          (r['payment_status'] == 'Paid') ? Icons.hourglass_empty : Icons.payments_outlined,
                                          size: 17,
                                          color: const Color(0xFF16A34A),
                                        ),
                                        const SizedBox(width: 8),
                                        Text((r['payment_status'] == 'Paid') ? 'Mark Payment Pending' : 'Mark Payment Paid'),
                                      ],
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'reopen',
                                    child: Row(
                                      children: [
                                        Icon(Icons.lock_open_outlined, size: 17, color: Color(0xFFD97706)),
                                        SizedBox(width: 8),
                                        Text('Reopen (Authorized)'),
                                      ],
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'slip',
                                    child: Row(
                                      children: [
                                        Icon(Icons.receipt_long_outlined, size: 17, color: AppTheme.primaryColor),
                                        SizedBox(width: 8),
                                        Text('Salary Slip'),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            )),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSalariesTab(double pad) {
    final deptMap = <String, String>{
      'All': 'All Departments',
      for (final d in _departments) '${d['id']}': '${d['name'] ?? ''}',
    };
    final roleMap = <String, String>{
      'All': 'All Designations',
      for (final r in _roles) '${r['id']}': '${r['role_name'] ?? ''}',
    };

    final filtered = _salaries.where((e) {
      if (_selectedDepartmentId != 'All' && e['department_id']?.toString() != _selectedDepartmentId) return false;
      if (_selectedRoleId != 'All' && e['role_id']?.toString() != _selectedRoleId) return false;
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        if (!(e['employee_name'] ?? '').toString().toLowerCase().contains(q) &&
            !(e['staff_unique_id'] ?? '').toString().toLowerCase().contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(pad, 0, pad, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section A: Designation Salary Settings
          Container(
            width: double.infinity,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppTheme.borderColor)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('A. Designation Salary Settings', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                      Text('Standard fixed monthly salary applied automatically when no individual override exists.',
                          style: TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor)),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppTheme.borderColor),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                    columns: const [
                      DataColumn(label: Text('Designation', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Default Monthly Salary', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('PF Applicable', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('OT Rate/hr', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Updated By', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Action', style: TextStyle(fontWeight: FontWeight.bold))),
                    ],
                    rows: _designationSalaries.map((d) {
                      return DataRow(cells: [
                        DataCell(Text('${d['designation_name']}', style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(_fmtCurrency(d['default_basic_salary']), style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryColor))),
                        DataCell(Text(d['pf_applicable'] != false
                            ? 'Yes (${d['custom_pf_percent'] ?? _settings['employee_pf_percent'] ?? 12}%)'
                            : 'No')),
                        DataCell(Text((double.tryParse('${d['ot_hourly_rate']}') ?? 0) == 0 ? 'Auto' : _fmtCurrency(d['ot_hourly_rate']))),
                        DataCell(Text('${d['updated_by_name'] ?? 'System'}')),
                        DataCell(IconButton(
                          tooltip: 'Edit',
                          onPressed: () => _showEditDesignationSalaryDialog(d),
                          icon: const Icon(Icons.edit_outlined, size: 19, color: AppTheme.primaryColor),
                        )),
                      ]);
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Section B: Individual Employee Salary Settings
          Container(
            width: double.infinity,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppTheme.borderColor)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('B. Individual Employee Salary Settings', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                          Text('Individual salary overrides take priority over designation defaults.',
                              style: TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor)),
                        ],
                      ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 200,
                              height: 40,
                              child: TextField(
                                decoration: InputDecoration(
                                  hintText: 'Search name or ID...',
                                  hintStyle: const TextStyle(fontSize: 12.5),
                                  prefixIcon: const Icon(Icons.search, size: 18),
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                onChanged: (v) => setState(() => _searchQuery = v),
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              width: 190,
                              child: CustomDropdownSearch(
                                label: '',
                                hint: 'All Departments',
                                height: 40,
                                hintFontSize: 12.5,
                                dropdownMap: deptMap,
                                value: _selectedDepartmentId,
                                onChanged: (v) => setState(() => _selectedDepartmentId = v ?? 'All'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              width: 190,
                              child: CustomDropdownSearch(
                                label: '',
                                hint: 'All Designations',
                                height: 40,
                                hintFontSize: 12.5,
                                dropdownMap: roleMap,
                                value: _selectedRoleId,
                                onChanged: (v) => setState(() => _selectedRoleId = v ?? 'All'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppTheme.borderColor),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                    columns: const [
                      DataColumn(label: Text('Employee ID', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Employee Name', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Department', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Designation', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Monthly Salary', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Action', style: TextStyle(fontWeight: FontWeight.bold))),
                    ],
                    rows: filtered.map((e) {
                      final isInd = e['is_individual_override'] == true;
                      return DataRow(
                        cells: [
                          DataCell(Text('${e['staff_unique_id'] ?? 'EMP-${e['employee_id']}'}')),
                          DataCell(Text('${e['employee_name']}', style: const TextStyle(fontWeight: FontWeight.bold))),
                          DataCell(Text('${e['department_name'] ?? 'General'}')),
                          DataCell(Text('${e['role_name'] ?? 'Staff'}')),
                          DataCell(Text(_fmtCurrency(e['basic_salary']), style: const TextStyle(fontWeight: FontWeight.bold))),
                          DataCell(isInd
                              ? PopupMenuButton<String>(
                                  icon: const Icon(Icons.more_vert, size: 20, color: AppTheme.textSecondaryColor),
                                  tooltip: 'Actions',
                                  onSelected: (val) {
                                    if (val == 'edit') {
                                      _showEditSalaryDialog(e);
                                    } else if (val == 'reset' && !_isBusy) {
                                      _revertToDefaultSalary(e);
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'edit',
                                      child: Row(
                                        children: [
                                          Icon(Icons.edit_outlined, size: 17, color: AppTheme.primaryColor),
                                          SizedBox(width: 8),
                                          Text('Edit'),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'reset',
                                      child: Row(
                                        children: [
                                          Icon(Icons.restart_alt_outlined, size: 17, color: Color(0xFFD97706)),
                                          SizedBox(width: 8),
                                          Text('Reset to Default'),
                                        ],
                                      ),
                                    ),
                                  ],
                                )
                              : IconButton(
                                  tooltip: 'Edit',
                                  onPressed: () => _showEditSalaryDialog(e),
                                  icon: const Icon(Icons.edit_outlined, size: 19, color: AppTheme.primaryColor),
                                )),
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

  Widget _buildOtTab(double pad) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(pad, 0, pad, 24),
      child: Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppTheme.borderColor)),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
            columns: const [
              DataColumn(label: Text('Employee', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Department', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Attendance OT', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Approved OT', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('OT Rate/hr', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('OT Amount', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Status', style: TextStyle(fontWeight: FontWeight.bold))),
              DataColumn(label: Text('Action', style: TextStyle(fontWeight: FontWeight.bold))),
            ],
            rows: _otApprovals.map((r) {
              final st = r['approval_status']?.toString() ?? 'Pending';
              return DataRow(
                cells: [
                  DataCell(Text('${r['employee_name']} (${r['role_name'] ?? ''})', style: const TextStyle(fontWeight: FontWeight.w600))),
                  DataCell(Text('${r['department_name'] ?? 'General'}')),
                  DataCell(Text(_fmtHoursFromMinutes(r['raw_ot_minutes']))),
                  DataCell(Text(_fmtHoursFromMinutes(r['approved_ot_minutes']), style: const TextStyle(fontWeight: FontWeight.bold))),
                  DataCell(Text(_fmtCurrency(r['effective_ot_rate']))),
                  DataCell(Text(_fmtCurrency(r['estimated_ot_amount']), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF16A34A)))),
                  DataCell(Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(color: _statusColor(st).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                    child: Text(st, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: _statusColor(st))),
                  )),
                  DataCell(IconButton(
                    tooltip: 'Edit / Verify OT',
                    onPressed: () => _showOtApprovalDialog(r),
                    icon: const Icon(Icons.edit_outlined, size: 19, color: AppTheme.primaryColor),
                  )),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildReportsTab(double pad) {
    final exportData = _buildReportExportData();
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(pad, 0, pad, 24),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppTheme.borderColor)),
        child: exportData.rows.isEmpty
            ? const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No payroll report data available for this month.')))
            : SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                  columns: exportData.headers.map((h) => DataColumn(label: Text(h, style: const TextStyle(fontWeight: FontWeight.bold)))).toList(),
                  rows: exportData.rows
                      .map((r) => DataRow(cells: r.map((c) => DataCell(Text(c))).toList()))
                      .toList(),
                ),
              ),
      ),
    );
  }
}

