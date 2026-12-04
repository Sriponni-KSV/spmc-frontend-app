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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Finalize Monthly Payroll?'),
        content: Text(
          'Finalizing payroll for ${DateFormat('MMMM yyyy').format(_selectedMonth)} will lock all Draft and Reviewed records against further edits.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: AppTheme.primaryButton,
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Finalize'),
          ),
        ],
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

  Future<void> _showSettingsDialog() async {
    bool pfEnabled = _settings['pf_enabled'] != false;
    bool applyCeiling = _settings['apply_pf_ceiling'] == true;
    final pfPercentCtrl = TextEditingController(text: '${_settings['employee_pf_percent'] ?? 12.00}');
    final pfCeilingCtrl = TextEditingController(text: '${_settings['pf_wage_ceiling'] ?? 15000.00}');
    final otMultCtrl = TextEditingController(text: '${_settings['ot_rate_multiplier'] ?? 2.00}');
    final defaultOtCtrl = TextEditingController(text: '${_settings['default_ot_hourly_rate'] ?? 0.00}');
    final workDaysCtrl = TextEditingController(text: '${_settings['standard_working_days_per_month'] ?? 26}');
    final hoursDayCtrl = TextEditingController(text: '${_settings['standard_hours_per_day'] ?? 8.00}');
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
                          decoration: const InputDecoration(labelText: 'Working Days / Month', border: OutlineInputBorder()),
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
                          'pf_wage_ceiling': double.tryParse(pfCeilingCtrl.text.trim()) ?? 15000.0,
                          'apply_pf_ceiling': applyCeiling,
                          'ot_rate_multiplier': double.tryParse(otMultCtrl.text.trim()) ?? 2.0,
                          'default_ot_hourly_rate': double.tryParse(defaultOtCtrl.text.trim()) ?? 0.0,
                          'standard_working_days_per_month': int.tryParse(workDaysCtrl.text.trim()) ?? 26,
                          'standard_hours_per_day': double.tryParse(hoursDayCtrl.text.trim()) ?? 8.0,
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
    DateTime effectiveDate = DateTime.tryParse(desig['effective_date']?.toString() ?? '') ?? DateTime.now();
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
                    decoration: const InputDecoration(labelText: 'Default Monthly Basic Salary (₹)', border: OutlineInputBorder()),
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
                    decoration: const InputDecoration(labelText: 'OT Hourly Rate ₹ (0 = auto from Basic)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: effectiveDate,
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2030),
                      );
                      if (picked != null) setD(() => effectiveDate = picked);
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(labelText: 'Effective Date', border: OutlineInputBorder()),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(DateFormat('dd MMM yyyy').format(effectiveDate)),
                          const Icon(Icons.calendar_today_outlined, size: 16),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: reasonCtrl,
                    decoration: const InputDecoration(labelText: 'Reason for Change *', border: OutlineInputBorder()),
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
                        _showSnack('Enter a valid non-negative Basic Salary.', isError: true);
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
                          'effective_date': DateFormat('yyyy-MM-dd').format(effectiveDate),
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
    DateTime effectiveDate = DateTime.tryParse(emp['effective_date']?.toString() ?? '') ?? DateTime.now();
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
                    decoration: const InputDecoration(labelText: 'Individual Monthly Basic Salary (₹)', border: OutlineInputBorder()),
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
                    decoration: const InputDecoration(labelText: 'OT Hourly Rate ₹ (0 = auto from Basic)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: effectiveDate,
                        firstDate: DateTime(2024),
                        lastDate: DateTime(2030),
                      );
                      if (picked != null) setD(() => effectiveDate = picked);
                    },
                    child: InputDecorator(
                      decoration: const InputDecoration(labelText: 'Effective Date', border: OutlineInputBorder()),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(DateFormat('dd MMM yyyy').format(effectiveDate)),
                          const Icon(Icons.calendar_today_outlined, size: 16),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: reasonCtrl,
                    decoration: const InputDecoration(labelText: 'Reason for Change *', border: OutlineInputBorder()),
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
                        _showSnack('Enter a valid non-negative Basic Salary.', isError: true);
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
                          'effective_date': DateFormat('yyyy-MM-dd').format(effectiveDate),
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

  void _showSalarySlipDialog(Map<String, dynamic> rec) {
    final monthLabel = DateFormat('MMMM yyyy').format(_selectedMonth);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.receipt_long_outlined, color: AppTheme.primaryColor),
            const SizedBox(width: 8),
            Expanded(child: Text('Salary Slip — $monthLabel', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${rec['employee_name']} (${rec['employee_unique_id'] ?? ''})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              Text('${rec['role_name'] ?? 'Staff'} • ${rec['department_name'] ?? 'General'} • Status: ${rec['status']}',
                  style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor)),
              const Divider(height: 20),
              _slipRow('Basic Salary', _fmtCurrency(rec['basic_salary']), isBold: true),
              _slipRow('Approved OT (${_fmtHoursFromMinutes(rec['approved_ot_minutes'])} @ ${_fmtCurrency(rec['ot_hourly_rate'])}/hr)',
                  '+ ${_fmtCurrency(rec['ot_amount'])}',
                  color: const Color(0xFF16A34A)),
              const Divider(height: 16),
              _slipRow('Employee PF Deduction (${rec['pf_percent']}%)', '- ${_fmtCurrency(rec['pf_deduction'])}',
                  color: const Color(0xFFDC2626)),
              _slipRow('Paid Leave (${rec['paid_leave_days'] ?? 0} days)', '₹0.00 (No deduction)'),
              _slipRow('Unpaid Leave Deduction (${rec['unpaid_leave_days'] ?? 0} days)', '- ${_fmtCurrency(rec['leave_deduction'])}',
                  color: const Color(0xFFDC2626)),
              const Divider(height: 20),
              _slipRow('Net Salary', _fmtCurrency(rec['net_salary']), isBold: true, color: AppTheme.primaryColor),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          ElevatedButton.icon(
            style: AppTheme.primaryButton,
            onPressed: () {
              printAttendancePdf(
                context: context,
                title: 'Salary Slip — ${rec['employee_name']} ($monthLabel)',
                subtitle: '${rec['employee_unique_id']} • ${rec['role_name']} • ${rec['department_name']} • Status: ${rec['status']}',
                headers: ['Component', 'Details', 'Amount'],
                rows: [
                  ['Basic Salary', 'Monthly Basic', _fmtCurrency(rec['basic_salary'])],
                  ['Approved Overtime', '${_fmtHoursFromMinutes(rec['approved_ot_minutes'])} @ ${_fmtCurrency(rec['ot_hourly_rate'])}/hr', '+ ${_fmtCurrency(rec['ot_amount'])}'],
                  ['Employee PF Deduction', '${rec['pf_percent']}%', '- ${_fmtCurrency(rec['pf_deduction'])}'],
                  ['Paid Leave', '${rec['paid_leave_days'] ?? 0} days', '₹0.00'],
                  ['Unpaid Leave Deduction', '${rec['unpaid_leave_days'] ?? 0} days', '- ${_fmtCurrency(rec['leave_deduction'])}'],
                  ['NET SALARY', 'Basic + OT - PF - Unpaid Leave', _fmtCurrency(rec['net_salary'])],
                ],
              );
            },
            icon: const Icon(Icons.print_outlined, size: 16),
            label: const Text('Print / Save PDF'),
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
        headers: ['Department', 'Employees', 'Basic Salary', 'Approved OT', 'OT Amount', 'PF Deduction', 'Unpaid Leave (d)', 'Leave Deduction', 'Net Salary'],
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
        headers: ['Employee ID', 'Name', 'Department', 'Basic Salary', 'PF %', 'PF Deduction'],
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
        headers: ['Employee ID', 'Name', 'Department', 'Basic Salary', 'Paid Leave (d)', 'Unpaid Leave (d)', 'Leave Deduction'],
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
      headers: ['Employee ID', 'Name', 'Department', 'Basic Salary', 'Approved OT', 'OT Amount', 'PF Deduction', 'Leave Deduction', 'Net Salary', 'Status'],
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
                              'Basic Salary, PF, Approved OT, Leave Deductions & Net Salary',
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
          padding: EdgeInsets.fromLTRB(pad, 0, pad, 14),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildTab(0, Icons.calculate_outlined, 'Monthly Payroll (${_records.length})'),
                const SizedBox(width: 8),
                _buildTab(1, Icons.account_balance_wallet_outlined, 'Salary Configuration (${_salaries.length})'),
                const SizedBox(width: 8),
                _buildTab(2, Icons.more_time_outlined, 'OT Approvals'),
                const SizedBox(width: 8),
                _buildTab(3, Icons.assessment_outlined, 'Reports & Export'),
              ],
            ),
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: active ? Colors.white : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: active ? AppTheme.primaryColor : AppTheme.borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: active ? AppTheme.primaryColor : AppTheme.textSecondaryColor),
            const SizedBox(width: 7),
            Text(label, style: TextStyle(fontSize: 13, fontWeight: active ? FontWeight.bold : FontWeight.w600, color: active ? AppTheme.primaryColor : AppTheme.textSecondaryColor)),
          ],
        ),
      ),
    );
  }

  Widget _buildPayrollTab(double pad) {
    final kpis = [
      ('Total Basic', _fmtCurrency(_summary['total_basic']), AppTheme.primaryColor),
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
          const SizedBox(height: 16),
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
                      label: const Text('Finalize Month'),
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
                        DataColumn(label: Text('Basic Salary', style: TextStyle(fontWeight: FontWeight.bold))),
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
                            DataCell(Text('- ${_fmtCurrency(r['pf_deduction'])}', style: const TextStyle(color: Color(0xFFD97706), fontWeight: FontWeight.w600))),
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
                              child: Text(status, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: _statusColor(status))),
                            )),
                            DataCell(PopupMenuButton<String>(
                              icon: const Icon(Icons.more_vert, size: 20, color: AppTheme.textSecondaryColor),
                              tooltip: 'Actions',
                              onSelected: (val) {
                                if (val == 'review' && !_isBusy) {
                                  _updateRecordStatus(r['id'] as int, 'Reviewed');
                                } else if (val == 'finalize' && !_isBusy) {
                                  _updateRecordStatus(r['id'] as int, 'Finalized');
                                } else if (val == 'slip') {
                                  _showSalarySlipDialog(r);
                                }
                              },
                              itemBuilder: (ctx) => [
                                if (status == 'Draft')
                                  const PopupMenuItem(
                                    value: 'review',
                                    child: Row(
                                      children: [
                                        Icon(Icons.rate_review_outlined, size: 17, color: Color(0xFF0284C7)),
                                        SizedBox(width: 8),
                                        Text('Review'),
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
                      Text('Standard monthly basic salary applied automatically when no individual override exists.',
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
                      DataColumn(label: Text('Default Basic Salary', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('PF Applicable', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('OT Rate/hr', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Effective Date', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Updated By', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Action', style: TextStyle(fontWeight: FontWeight.bold))),
                    ],
                    rows: _designationSalaries.map((d) {
                      final eff = DateTime.tryParse(d['effective_date']?.toString() ?? '');
                      return DataRow(cells: [
                        DataCell(Text('${d['designation_name']}', style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(_fmtCurrency(d['default_basic_salary']), style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.primaryColor))),
                        DataCell(Text(d['pf_applicable'] != false
                            ? 'Yes (${d['custom_pf_percent'] ?? _settings['employee_pf_percent'] ?? 12}%)'
                            : 'No')),
                        DataCell(Text((double.tryParse('${d['ot_hourly_rate']}') ?? 0) == 0 ? 'Auto' : _fmtCurrency(d['ot_hourly_rate']))),
                        DataCell(Text(eff != null ? DateFormat('dd MMM yyyy').format(eff) : '-')),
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
                      DataColumn(label: Text('Basic Salary', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Salary Type', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Effective Date', style: TextStyle(fontWeight: FontWeight.bold))),
                      DataColumn(label: Text('Action', style: TextStyle(fontWeight: FontWeight.bold))),
                    ],
                    rows: filtered.map((e) {
                      final isInd = e['is_individual_override'] == true;
                      final eff = DateTime.tryParse(e['effective_date']?.toString() ?? '');
                      return DataRow(
                        cells: [
                          DataCell(Text('${e['staff_unique_id'] ?? 'EMP-${e['employee_id']}'}')),
                          DataCell(Text('${e['employee_name']}', style: const TextStyle(fontWeight: FontWeight.bold))),
                          DataCell(Text('${e['department_name'] ?? 'General'}')),
                          DataCell(Text('${e['role_name'] ?? 'Staff'}')),
                          DataCell(Text(_fmtCurrency(e['basic_salary']), style: const TextStyle(fontWeight: FontWeight.bold))),
                          DataCell(Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isInd ? const Color(0xFF7C3AED).withValues(alpha: 0.12) : const Color(0xFF16A34A).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${e['salary_type'] ?? 'Designation Default'}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: isInd ? const Color(0xFF7C3AED) : const Color(0xFF16A34A),
                              ),
                            ),
                          )),
                          DataCell(Text(eff != null ? DateFormat('dd MMM yyyy').format(eff) : '-')),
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
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(pad, 0, pad, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppTheme.borderColor)),
            child: Align(
              alignment: Alignment.centerRight,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 215,
                      child: CustomDropdownSearch(
                        label: '',
                        hint: 'Select Report',
                        height: 40,
                        hintFontSize: 12.5,
                        dropdownMap: reportMap,
                        value: _reportType,
                        onChanged: (v) {
                          setState(() => _reportType = v ?? 'monthly');
                          _loadReport();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 185,
                      child: CustomDropdownSearch(
                        label: '',
                        hint: 'All Departments',
                        height: 40,
                        hintFontSize: 12.5,
                        dropdownMap: deptMap,
                        value: _selectedDepartmentId,
                        onChanged: (v) {
                          setState(() => _selectedDepartmentId = v ?? 'All');
                          _loadReport();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: 40,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), foregroundColor: Colors.white),
                        onPressed: exportData.rows.isEmpty
                            ? null
                            : () => exportAttendanceCsv(
                                  context: context,
                                  filename: 'payroll_${_reportType}_$_monthStr',
                                  headers: exportData.headers,
                                  rows: exportData.rows,
                                ),
                        icon: const Icon(Icons.table_view_outlined, size: 16),
                        label: const Text('Export Excel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: 40,
                      child: ElevatedButton.icon(
                        style: AppTheme.primaryButton,
                        onPressed: exportData.rows.isEmpty
                            ? null
                            : () => printAttendancePdf(
                                  context: context,
                                  title: 'Payroll Report (${_reportType.toUpperCase()})',
                                  subtitle: 'Month: ${DateFormat('MMMM yyyy').format(_selectedMonth)}',
                                  headers: exportData.headers,
                                  rows: exportData.rows,
                                ),
                        icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                        label: const Text('Print / PDF'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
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
        ],
      ),
    );
  }
}

