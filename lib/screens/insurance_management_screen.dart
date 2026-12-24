import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../controllers/insurance_controller.dart';
import '../providers/auth_provider.dart';
import '../services/media_service.dart';
import '../utils/app_theme.dart';
import '../widgets/custom_dropdown_search.dart';

class InsuranceManagementScreen extends StatefulWidget {
  const InsuranceManagementScreen({super.key});

  @override
  State<InsuranceManagementScreen> createState() => _InsuranceManagementScreenState();
}

class _InsuranceManagementScreenState extends State<InsuranceManagementScreen> {
  final InsuranceController _controller = InsuranceController();
  final TextEditingController _searchController = TextEditingController();

  int _activeTab = 0; // 0 = My Pending Tasks, 1 = All Claims, 2 = Admin Setup
  List<Map<String, dynamic>> _myTasks = [];
  List<Map<String, dynamic>> _allClaims = [];
  List<Map<String, dynamic>> _payers = [];
  Map<String, dynamic>? _selectedClaim;

  bool _isLoading = true;
  bool _isMutating = false;
  String? _error;
  Timer? _slaTicker;

  @override
  void initState() {
    super.initState();
    _loadInitial();
    _slaTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _slaTicker?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  String _normalizedRole(BuildContext context) {
    final raw = (Provider.of<AuthProvider>(context, listen: false).user?.role ?? '').trim().toLowerCase();
    if (raw == 'admin' || raw == 'super admin' || raw == 'supervisor') return 'Admin';
    if (raw == 'front desk' || raw == 'receptionist' || raw == 'reception') return 'Front Desk';
    if (raw == 'doctor' || raw == 'anaesthetist') return 'Doctor';
    if (raw == 'nurse' || raw == 'head nurse') return 'Nurse';
    return 'Other';
  }

  Future<void> _loadInitial() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _controller.fetchMyTasks(),
        _controller.fetchClaims(q: _searchController.text.trim()),
        _controller.fetchPayers(),
      ]);
      if (!mounted) return;
      setState(() {
        _myTasks = results[0];
        _allClaims = results[1];
        _payers = results[2];
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _openClaim(int claimId) async {
    setState(() => _isMutating = true);
    try {
      final detail = await _controller.fetchClaimDetail(claimId);
      if (!mounted) return;
      setState(() {
        _selectedClaim = detail;
        _isMutating = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isMutating = false);
      _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
      ),
    );
  }

  Color _statusColor(String status, {bool isEmergency = false}) {
    if (status == 'Rejected' || status == 'Self-Pay Converted') return const Color(0xFFDC2626);
    if (status == 'Pre-auth Approved' || status == 'Settled' || status == 'Closed') return const Color(0xFF16A34A);
    if (isEmergency) return const Color(0xFFDC2626);
    return const Color(0xFFD97706); // Amber for pending / in-progress / query / submitted
  }

  String _formatSlaCountdown(String? dueIso) {
    if (dueIso == null || dueIso.isEmpty) return '';
    final due = DateTime.tryParse(dueIso)?.toLocal();
    if (due == null) return '';
    final diff = due.difference(DateTime.now());
    if (diff.isNegative) {
      final mins = diff.inMinutes.abs();
      return 'SLA Overdue by ${mins}m';
    }
    final hrs = diff.inHours;
    final mins = diff.inMinutes % 60;
    return hrs > 0 ? '${hrs}h ${mins}m left' : '${mins}m left';
  }

  @override
  Widget build(BuildContext context) {
    final role = _normalizedRole(context);
    final isMobile = MediaQuery.of(context).size.width < 850;

    if (_selectedClaim != null) {
      return _buildSingleClaimWorkspace(_selectedClaim!, role, isMobile);
    }

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: RefreshIndicator(
        onRefresh: _loadInitial,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(isMobile ? 14 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Insurance & TPA Management',
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Logged in as $role • Guided step-by-step cashless & reimbursement claims',
                        style: const TextStyle(fontSize: 13, color: AppTheme.textSecondaryColor),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      if (role == 'Front Desk' || role == 'Admin')
                        ElevatedButton.icon(
                          onPressed: _isMutating ? null : _showNewClaimDialog,
                          icon: const Icon(Icons.add_circle_outline, size: 18, color: Colors.white),
                          label: const Text('New Insured Claim', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryColor,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      OutlinedButton.icon(
                        onPressed: _isLoading ? null : _loadInitial,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Refresh'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Tabs
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text('My Pending Tasks (${_myTasks.length})'),
                    selected: _activeTab == 0,
                    onSelected: (_) => setState(() => _activeTab = 0),
                    selectedColor: AppTheme.primaryColor,
                    labelStyle: TextStyle(color: _activeTab == 0 ? Colors.white : AppTheme.textPrimaryColor, fontWeight: FontWeight.w600),
                  ),
                  ChoiceChip(
                    label: Text('All Claims (${_allClaims.length})'),
                    selected: _activeTab == 1,
                    onSelected: (_) => setState(() => _activeTab = 1),
                    selectedColor: AppTheme.primaryColor,
                    labelStyle: TextStyle(color: _activeTab == 1 ? Colors.white : AppTheme.textPrimaryColor, fontWeight: FontWeight.w600),
                  ),
                  if (role == 'Admin')
                    ChoiceChip(
                      label: Text('Admin Setup (${_payers.length} Payers)'),
                      selected: _activeTab == 2,
                      onSelected: (_) => setState(() => _activeTab = 2),
                      selectedColor: AppTheme.primaryColor,
                      labelStyle: TextStyle(color: _activeTab == 2 ? Colors.white : AppTheme.textPrimaryColor, fontWeight: FontWeight.w600),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              if (_activeTab != 2) ...[
                // Search Bar (Name, UHID, Phone, Claim Number)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.borderColor),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          onSubmitted: (_) => _loadInitial(),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: 'Search by patient name, UHID (SPMC-PT-...), phone, or claim number (CLM-...)',
                            prefixIcon: const Icon(Icons.search, size: 20),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.close, size: 17),
                                    onPressed: () {
                                      _searchController.clear();
                                      _loadInitial();
                                    },
                                  )
                                : null,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: _loadInitial,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                        ),
                        child: const Text('Search'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 64),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(10)),
                  child: Text(_error!, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
                )
              else if (_activeTab == 2 && role == 'Admin')
                _buildAdminSetupView(isMobile)
              else
                _buildClaimsList(_activeTab == 0 ? _myTasks : _allClaims, role),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildClaimsList(List<Map<String, dynamic>> items, String role) {
    if (items.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(36),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: Column(
          children: [
            Icon(Icons.verified_user_outlined, size: 46, color: Colors.grey.shade400),
            const SizedBox(height: 10),
            Text(
              _activeTab == 0 ? 'No pending insurance tasks for $role right now.' : 'No matching insurance claims found.',
              style: const TextStyle(fontSize: 14, color: AppTheme.textSecondaryColor),
            ),
          ],
        ),
      );
    }

    return Column(
      children: items.map((c) {
        final status = (c['status'] ?? 'Draft').toString();
        final isEmerg = c['is_emergency'] == true;
        final col = _statusColor(status, isEmergency: isEmerg);
        final slaText = status == 'Pre-auth Sent' ? _formatSlaCountdown(c['preauth_due_at']?.toString()) : '';

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          color: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: isEmerg ? Colors.red.shade300 : AppTheme.borderColor),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _openClaim(c['id'] as int),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              c['claim_number']?.toString() ?? '--',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5, color: AppTheme.primaryColor),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                              decoration: BoxDecoration(
                                color: col.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(status, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: col)),
                            ),
                            if (isEmerg)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(16)),
                                child: const Text('EMERGENCY', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.red)),
                              ),
                            if (slaText.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: slaText.contains('Overdue') ? Colors.red.shade50 : Colors.amber.shade50,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Text(
                                  slaText,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: slaText.contains('Overdue') ? Colors.red : Colors.amber.shade900,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${c['patient_name'] ?? 'Patient'} (${c['patient_uhid'] ?? '--'}) • ${c['patient_phone'] ?? '--'}',
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${c['payer_name'] ?? 'Payer'} • Policy: ${c['policy_number'] ?? '--'} • ${c['claim_type'] ?? 'Cashless'}',
                          style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: () => _openClaim(c['id'] as int),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                    child: const Text('Open'),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ===========================================================================
  // SINGLE-PAGE CLAIM WORKSPACE (One page per claim, progress bar + Next Step)
  // ===========================================================================
  Widget _buildSingleClaimWorkspace(Map<String, dynamic> claim, String role, bool isMobile) {
    final status = (claim['status'] ?? 'Draft').toString();
    final isEmerg = claim['is_emergency'] == true;
    final col = _statusColor(status, isEmergency: isEmerg);
    final docs = List<Map<String, dynamic>>.from(claim['documents'] ?? []);
    final queries = List<Map<String, dynamic>>.from(claim['queries'] ?? []);
    final auditLogs = List<Map<String, dynamic>>.from(claim['audit_logs'] ?? []);
    final blockers = Map<String, dynamic>.from(claim['blockers'] ?? {});
    final missingDocs = List<String>.from(blockers['preauth_missing_docs'] ?? []);
    final missingClinical = blockers['preauth_missing_clinical'] == true;
    final slaText = status == 'Pre-auth Sent' ? _formatSlaCountdown(claim['preauth_due_at']?.toString()) : '';

    const steps = [
      'Draft',
      'Eligibility Verified',
      'Clinical Ready',
      'Pre-auth Sent',
      'Pre-auth Approved',
      'Enhancement Sent',
      'Discharge Pending',
      'Submitted',
      'Settled',
    ];
    int stepIdx = steps.indexOf(status);
    if (status == 'Query Raised') stepIdx = 3;
    if (stepIdx < 0) stepIdx = 0;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 14 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Bar
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () {
                    setState(() => _selectedClaim = null);
                    _loadInitial();
                  },
                  icon: const Icon(Icons.arrow_back, size: 17),
                  label: const Text('Back to Tasks'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${claim['claim_number']} • ${claim['patient_name']} (${claim['patient_uhid']})',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${claim['payer_name']} • Policy: ${claim['policy_number'] ?? '--'} • ${claim['claim_type']}',
                        style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: col.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20)),
                  child: Text(status, style: TextStyle(fontWeight: FontWeight.bold, color: col)),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Progress Bar
            LinearProgressIndicator(
              value: (stepIdx + 1) / steps.length,
              minHeight: 8,
              borderRadius: BorderRadius.circular(6),
              backgroundColor: Colors.grey.shade200,
              color: col,
            ),
            const SizedBox(height: 14),

            // Primary Next Step Banner + Blocker Message
            _buildNextStepBanner(claim, role, missingDocs, missingClinical, slaText),
            const SizedBox(height: 16),

            // Responsive Body
            LayoutBuilder(
              builder: (context, constraints) {
                final leftCol = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSectionCard(
                      title: 'Patient, Policy & Clinical Details',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _kv('Patient / Phone', '${claim['patient_name']} (${claim['patient_phone'] ?? '--'})'),
                          _kv('Doctor', claim['doctor_name']?.toString() ?? 'Not assigned'),
                          _kv('Eligibility', '${claim['eligibility_status'] ?? 'Pending'}${claim['eligibility_notes'] != null ? ' (${claim['eligibility_notes']})' : ''}'),
                          const Divider(height: 18),
                          _kv('Diagnosis', (claim['diagnosis'] ?? '').toString().isEmpty ? 'Pending Doctor Entry' : claim['diagnosis'].toString()),
                          _kv('Treatment Plan', (claim['treatment_plan'] ?? '').toString().isEmpty ? 'Pending Doctor Entry' : claim['treatment_plan'].toString()),
                          _kv('Est. Stay', claim['estimated_stay_days'] != null ? '${claim['estimated_stay_days']} day(s)' : '--'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _buildSectionCard(
                      title: 'Payer Queries (${queries.length})',
                      child: queries.isEmpty
                          ? const Text('No queries raised.', style: TextStyle(color: AppTheme.textSecondaryColor, fontSize: 13))
                          : Column(
                              children: queries.map((q) {
                                final qStatus = q['status'] ?? 'Open';
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppTheme.backgroundColor,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppTheme.borderColor),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('${q['query_type']} Query • $qStatus', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                      const SizedBox(height: 4),
                                      Text(q['query_text']?.toString() ?? '', style: const TextStyle(fontSize: 13)),
                                      if ((q['reply_text'] ?? '').toString().isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Text('Reply: ${q['reply_text']}', style: const TextStyle(fontSize: 12.5, color: Colors.green, fontWeight: FontWeight.w600)),
                                      ],
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        children: [
                                          if ((role == 'Doctor' || role == 'Admin') && qStatus == 'Open')
                                            ElevatedButton(
                                              onPressed: () => _showQueryReplyDialog(claim['id'] as int, q['id'] as int, sendNow: false),
                                              child: const Text('Reply to Medical Query'),
                                            ),
                                          if ((role == 'Front Desk' || role == 'Admin') && qStatus != 'Sent to Payer')
                                            ElevatedButton(
                                              onPressed: () => _showQueryReplyDialog(claim['id'] as int, q['id'] as int, sendNow: true, existingReply: q['reply_text']?.toString()),
                                              child: const Text('Send Reply to Payer'),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                    ),
                  ],
                );

                final rightCol = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (role != 'Nurse')
                      _buildSectionCard(
                        title: 'Financial Summary',
                        child: Column(
                          children: [
                            _kv('Sum Insured / Balance', '₹${claim['sum_insured'] ?? 0} / ₹${claim['balance_sum_insured'] ?? 0}'),
                            _kv('Pre-Auth Estimate', '₹${claim['estimated_amount'] ?? 0}'),
                            _kv('Approved Amount', '₹${claim['approved_amount'] ?? 0}'),
                          ],
                        ),
                      ),
                    if (role != 'Nurse') const SizedBox(height: 14),
                    _buildSectionCard(
                      title: 'Documents (${docs.length})',
                      trailing: OutlinedButton.icon(
                        onPressed: _isMutating ? null : () => _showUploadDocDialog(claim),
                        icon: const Icon(Icons.upload_file, size: 16),
                        label: const Text('Upload Doc'),
                      ),
                      child: docs.isEmpty
                          ? const Text('No documents uploaded yet.', style: TextStyle(color: AppTheme.textSecondaryColor, fontSize: 13))
                          : Column(
                              children: docs.map((d) => ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(Icons.description_outlined, color: AppTheme.primaryColor),
                                    title: Text(d['document_type']?.toString() ?? 'Document', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                    subtitle: Text('${d['stage']} • ${d['file_name']}', style: const TextStyle(fontSize: 11.5)),
                                  )).toList(),
                            ),
                    ),
                    const SizedBox(height: 14),
                    _buildSectionCard(
                      title: 'Audit Trail (${auditLogs.length})',
                      child: Column(
                        children: auditLogs.take(10).map((a) {
                          String ts = '';
                          if (a['created_at'] != null) {
                            final dt = DateTime.tryParse(a['created_at'].toString());
                            if (dt != null) ts = DateFormat('dd MMM, hh:mm a').format(dt.toLocal());
                          }
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.history, size: 15, color: AppTheme.primaryColor),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${a['action']} — ${a['actor_name']} (${a['actor_role']}) • $ts',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                );

                if (constraints.maxWidth < 850) {
                  return Column(children: [leftCol, const SizedBox(height: 14), rightCol]);
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: leftCol),
                    const SizedBox(width: 16),
                    Expanded(flex: 2, child: rightCol),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNextStepBanner(
    Map<String, dynamic> claim,
    String role,
    List<String> missingDocs,
    bool missingClinical,
    String slaText,
  ) {
    final status = (claim['status'] ?? 'Draft').toString();
    final isEmerg = claim['is_emergency'] == true;
    String title = 'Current Status: $status';
    String? blocker;
    String? buttonLabel;
    VoidCallback? onAction;

    if (status == 'Draft' && (role == 'Front Desk' || role == 'Admin')) {
      title = isEmerg
          ? 'Emergency Admission: Verify Eligibility or Send Immediate Pre-Auth'
          : 'Step 2: Verify Policy Eligibility & Sum Insured';
      buttonLabel = 'Verify Eligibility';
      onAction = () => _showEligibilityDialog(claim);
    } else if ((status == 'Eligibility Verified' || (isEmerg && missingClinical)) && (role == 'Doctor' || role == 'Admin')) {
      title = 'Step 3: Enter Diagnosis, Treatment Plan & Estimated Stay';
      buttonLabel = 'Enter Clinical Details';
      onAction = () => _showClinicalDialog(claim);
    } else if ((status == 'Clinical Ready' || status == 'Eligibility Verified' || (isEmerg && status == 'Draft')) &&
        (role == 'Front Desk' || role == 'Admin')) {
      title = 'Step 4: Send Pre-Auth Request to Payer';
      if (!isEmerg && missingClinical) {
        blocker = 'Blocked: Waiting for Doctor to enter Diagnosis & Treatment Plan.';
      } else if (!isEmerg && missingDocs.isNotEmpty) {
        blocker = 'Blocked: Missing mandatory document(s): ${missingDocs.join(', ')}';
      }
      buttonLabel = 'Send Pre-Auth';
      onAction = blocker == null ? () => _showPreAuthDialog(claim) : null;
    } else if (status == 'Pre-auth Sent' && (role == 'Front Desk' || role == 'Admin')) {
      title = 'Step 5: Waiting for Payer Response ${slaText.isNotEmpty ? '($slaText)' : ''}';
      buttonLabel = 'Record Payer Response';
      onAction = () => _showPayerResponseDialog(claim);
    } else if (status == 'Query Raised') {
      title = 'Step 5b: Payer Raised Query — Reply Required';
    } else if (status == 'Pre-auth Approved') {
      title = 'Pre-Auth Approved (Phase 2 covers Treatment, 80% Enhancement, Discharge & Submission)';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: blocker != null ? Colors.red.shade50 : AppTheme.primaryColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: blocker != null ? Colors.red.shade300 : AppTheme.primaryColor.withValues(alpha: 0.35)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor)),
              if (blocker != null) ...[
                const SizedBox(height: 4),
                Text(blocker, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.red)),
              ],
            ],
          ),
          if (buttonLabel != null)
            ElevatedButton(
              onPressed: _isMutating ? null : onAction,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: Text(buttonLabel, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({required String title, required Widget child, Widget? trailing}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold))),
              ?trailing,
            ],
          ),
          const Divider(height: 20),
          child,
        ],
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 150, child: Text(k, style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor))),
          Expanded(child: Text(v, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }

  // ===========================================================================
  // ADMIN SETUP VIEW (Payers, Tariffs, Checklists, Rules)
  // ===========================================================================
  Widget _buildAdminSetupView(bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('Configured Insurers, TPAs & Govt Schemes', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            ElevatedButton.icon(
              onPressed: _showAddPayerDialog,
              icon: const Icon(Icons.add, size: 17, color: Colors.white),
              label: const Text('Add Payer / TPA', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ..._payers.map((p) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              color: Colors.white,
              surfaceTintColor: Colors.white,
              child: ListTile(
                title: Text('${p['name']} (${p['payer_code']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(
                  '${p['payer_type']} • Pre-Auth SLA: ${p['preauth_sla_minutes']}m • Discharge SLA: ${p['discharge_sla_minutes']}m • Room Limit: ₹${p['room_rent_limit_per_day'] ?? 0}/day • Co-pay: ${p['copay_percent'] ?? 0}%',
                  style: const TextStyle(fontSize: 12.5),
                ),
                trailing: OutlinedButton(
                  onPressed: () => _showPayerRulesDialog(p),
                  child: const Text('Edit Rules'),
                ),
              ),
            )),
      ],
    );
  }

  // ===========================================================================
  // SHARED FORM & DIALOG UI HELPERS (Matches App Standard + Red Required Stars)
  // ===========================================================================
  Widget _buildFormLabel(String label, {bool isRequired = false}) {
    final clean = label.replaceAll('*', '').trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: RichText(
        text: TextSpan(
          text: clean,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.getTextPrimaryColor(context),
          ),
          children: isRequired
              ? const [
                  TextSpan(
                    text: ' *',
                    style: TextStyle(
                      color: AppTheme.dangerColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ]
              : const [],
        ),
      ),
    );
  }

  Widget _buildFormInput({
    required TextEditingController controller,
    required String label,
    String? hint,
    bool isRequired = false,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildFormLabel(label, isRequired: isRequired),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            hintText: hint ?? 'Enter ${label.replaceAll('*', '').trim().toLowerCase()}',
            hintStyle: TextStyle(fontSize: 13, color: Colors.grey.shade400),
            isDense: true,
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppTheme.primaryColor, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDialogTitle(BuildContext ctx, IconData icon, String title, {String? subtitle}) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppTheme.primaryColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppTheme.primaryColor, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              if (subtitle != null)
                Text(subtitle, style: const TextStyle(fontSize: 12, color: Colors.black54, fontWeight: FontWeight.normal)),
            ],
          ),
        ),
        IconButton(
          onPressed: () => Navigator.pop(ctx),
          icon: const Icon(Icons.close, size: 20),
          tooltip: 'Close',
        ),
      ],
    );
  }

  // ===========================================================================
  // DIALOGS (Steps 1-5 + Admin Setup)
  // ===========================================================================
  Future<void> _showNewClaimDialog() async {
    final searchRes = await _controller.searchPatientsForClaim('');
    if (!mounted) return;
    final patients = List<Map<String, dynamic>>.from(searchRes['patients'] ?? []);
    final doctors = List<Map<String, dynamic>>.from(searchRes['doctors'] ?? []);

    String? selectedPatientId;
    String? selectedPayerId = _payers.isNotEmpty ? _payers.first['id'].toString() : null;
    String? selectedDoctorId;
    String claimType = 'Cashless';
    bool isEmergency = false;
    final policyNoCtrl = TextEditingController();
    final holderCtrl = TextEditingController();
    final sumCtrl = TextEditingController(text: '300000');
    int? activeAdmissionId;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: _buildDialogTitle(ctx, Icons.person_add_alt_1_outlined, 'Register Insured Patient Claim', subtitle: 'Step 1 • Auto-fills from ERP'),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomDropdownSearch(
                    label: 'Patient (Auto-fills from ERP)',
                    requiredMark: true,
                    dropdownMap: {
                      for (final p in patients) p['id'].toString(): '${p['name']} (${p['uhid']}) • ${p['phone'] ?? ''}',
                    },
                    value: selectedPatientId,
                    onChanged: (v) {
                      setD(() {
                        selectedPatientId = v;
                        final match = patients.firstWhere((e) => e['id'].toString() == v, orElse: () => {});
                        if (match.isNotEmpty) {
                          holderCtrl.text = match['name']?.toString() ?? '';
                          activeAdmissionId = match['active_admission_id'] as int?;
                          if (match['admission_doctor_id'] != null) {
                            selectedDoctorId = match['admission_doctor_id'].toString();
                          }
                          if ((match['admission_type'] ?? '').toString().toLowerCase() == 'emergency') {
                            isEmergency = true;
                          }
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  CustomDropdownSearch(
                    label: 'Insurer / TPA / Scheme',
                    requiredMark: true,
                    readOnly: true,
                    dropdownMap: {for (final pay in _payers) pay['id'].toString(): '${pay['name']} (${pay['payer_type']})'},
                    value: selectedPayerId,
                    onChanged: (v) => setD(() => selectedPayerId = v),
                  ),
                  const SizedBox(height: 12),
                  CustomDropdownSearch(
                    label: 'Treating Doctor',
                    dropdownMap: {for (final d in doctors) d['id'].toString(): '${d['fullname']} (${d['role']})'},
                    value: selectedDoctorId,
                    onChanged: (v) => setD(() => selectedDoctorId = v),
                  ),
                  const SizedBox(height: 12),
                  _buildFormInput(
                    controller: policyNoCtrl,
                    label: 'Policy Number',
                    hint: 'e.g. SH-9928374',
                    isRequired: true,
                  ),
                  const SizedBox(height: 12),
                  _buildFormInput(
                    controller: holderCtrl,
                    label: 'Policy Holder Name',
                    hint: 'Full name as on insurance card',
                    isRequired: true,
                  ),
                  const SizedBox(height: 12),
                  _buildFormInput(
                    controller: sumCtrl,
                    label: 'Sum Insured (₹)',
                    hint: 'e.g. 300000',
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 12),
                  _buildFormLabel('Claim Type', isRequired: true),
                  RadioGroup<String>(
                    groupValue: claimType,
                    onChanged: (v) => setD(() => claimType = v ?? 'Cashless'),
                    child: const Row(
                      children: [
                        Expanded(
                          child: RadioListTile<String>(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text('Cashless', style: TextStyle(fontSize: 13)),
                            value: 'Cashless',
                          ),
                        ),
                        Expanded(
                          child: RadioListTile<String>(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text('Reimbursement', style: TextStyle(fontSize: 13)),
                            value: 'Reimbursement',
                          ),
                        ),
                      ],
                    ),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: isEmergency,
                    onChanged: (v) => setD(() => isEmergency = v == true),
                    title: const Text('Emergency Admission (Treat first, request pre-auth immediately)', style: TextStyle(fontSize: 13)),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (selectedPatientId == null || selectedPayerId == null || policyNoCtrl.text.trim().isEmpty || holderCtrl.text.trim().isEmpty) {
                  _showSnack('Please fill all required fields.', isError: true);
                  return;
                }
                Navigator.pop(ctx);
                setState(() => _isMutating = true);
                try {
                  final created = await _controller.createClaim({
                    'patient_id': int.parse(selectedPatientId!),
                    'payer_id': int.parse(selectedPayerId!),
                    if (activeAdmissionId != null) 'admission_id': activeAdmissionId,
                    if (selectedDoctorId != null) 'doctor_id': int.parse(selectedDoctorId!),
                    'claim_type': claimType,
                    'is_emergency': isEmergency,
                    'policy_number': policyNoCtrl.text.trim(),
                    'policy_holder_name': holderCtrl.text.trim(),
                    'sum_insured': double.tryParse(sumCtrl.text.trim()) ?? 0,
                  });
                  if (!mounted) return;
                  setState(() {
                    _selectedClaim = created;
                    _isMutating = false;
                  });
                  _showSnack('Claim ${created['claim_number']} created (Draft).');
                } catch (e) {
                  setState(() => _isMutating = false);
                  _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, foregroundColor: Colors.white),
              child: const Text('Create Claim'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEligibilityDialog(Map<String, dynamic> claim) async {
    bool isEligible = true;
    final balCtrl = TextEditingController(text: (claim['balance_sum_insured'] ?? claim['sum_insured'] ?? 0).toString());
    final notesCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: _buildDialogTitle(ctx, Icons.verified_outlined, 'Verify Eligibility & Limits', subtitle: 'Step 2 • Check cover & balance sum insured'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  value: isEligible,
                  onChanged: (v) => setD(() => isEligible = v),
                  title: Text(isEligible ? 'Policy is Eligible' : 'Not Eligible (Convert to Self-Pay)'),
                ),
                const SizedBox(height: 10),
                if (isEligible)
                  _buildFormInput(
                    controller: balCtrl,
                    label: 'Balance Sum Insured (₹)',
                    hint: 'Available balance sum insured',
                    keyboardType: TextInputType.number,
                  ),
                const SizedBox(height: 12),
                _buildFormInput(
                  controller: notesCtrl,
                  label: isEligible ? 'Verification Notes (optional)' : 'Reason for Not Eligible',
                  hint: isEligible ? 'Enter verification remarks' : 'Explain why policy is not eligible',
                  isRequired: !isEligible,
                  maxLines: 2,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (!isEligible && notesCtrl.text.trim().isEmpty) {
                  _showSnack('Please enter the reason why it is not eligible.', isError: true);
                  return;
                }
                Navigator.pop(ctx);
                setState(() => _isMutating = true);
                try {
                  final updated = await _controller.verifyEligibility(claim['id'] as int, {
                    'is_eligible': isEligible,
                    'balance_sum_insured': double.tryParse(balCtrl.text.trim()),
                    'eligibility_notes': notesCtrl.text.trim(),
                  });
                  if (!mounted) return;
                  setState(() {
                    _selectedClaim = updated;
                    _isMutating = false;
                  });
                } catch (e) {
                  setState(() => _isMutating = false);
                  _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, foregroundColor: Colors.white),
              child: const Text('Save Eligibility'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showClinicalDialog(Map<String, dynamic> claim) async {
    final diagCtrl = TextEditingController(text: claim['diagnosis']?.toString() ?? '');
    final icdCtrl = TextEditingController(text: claim['icd_code']?.toString() ?? '');
    final planCtrl = TextEditingController(text: claim['treatment_plan']?.toString() ?? '');
    final stayCtrl = TextEditingController(text: (claim['estimated_stay_days'] ?? 3).toString());

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: _buildDialogTitle(ctx, Icons.medical_information_outlined, 'Clinical Details (Doctor)', subtitle: 'Step 3 • Diagnosis & Treatment Plan'),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFormInput(controller: diagCtrl, label: 'Diagnosis', hint: 'Primary / provisional diagnosis', isRequired: true),
              const SizedBox(height: 12),
              _buildFormInput(controller: icdCtrl, label: 'ICD-10 Code (optional)', hint: 'e.g. K35.80'),
              const SizedBox(height: 12),
              _buildFormInput(controller: planCtrl, label: 'Treatment Plan', hint: 'Planned procedure / medical management', isRequired: true, maxLines: 2),
              const SizedBox(height: 12),
              _buildFormInput(controller: stayCtrl, label: 'Estimated Stay (Days)', hint: 'e.g. 3', keyboardType: TextInputType.number),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (diagCtrl.text.trim().isEmpty || planCtrl.text.trim().isEmpty) {
                _showSnack('Diagnosis and treatment plan are required.', isError: true);
                return;
              }
              Navigator.pop(ctx);
              setState(() => _isMutating = true);
              try {
                final updated = await _controller.saveClinicalDetails(claim['id'] as int, {
                  'diagnosis': diagCtrl.text.trim(),
                  'icd_code': icdCtrl.text.trim(),
                  'treatment_plan': planCtrl.text.trim(),
                  'estimated_stay_days': int.tryParse(stayCtrl.text.trim()) ?? 1,
                });
                if (!mounted) return;
                setState(() {
                  _selectedClaim = updated;
                  _isMutating = false;
                });
              } catch (e) {
                setState(() => _isMutating = false);
                _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, foregroundColor: Colors.white),
            child: const Text('Save Clinical Details'),
          ),
        ],
      ),
    );
  }

  Future<void> _showPreAuthDialog(Map<String, dynamic> claim) async {
    final tariffs = List<Map<String, dynamic>>.from(claim['tariffs'] ?? []);
    final defaultAmt = tariffs.isNotEmpty ? (tariffs.first['payer_rate'] ?? 50000) : 50000;
    final estCtrl = TextEditingController(text: defaultAmt.toString());

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: _buildDialogTitle(ctx, Icons.send_outlined, 'Send Pre-Auth Request', subtitle: 'Step 4 • Starts SLA countdown'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFormInput(
                controller: estCtrl,
                label: 'Estimated Cost from Payer Tariff (₹)',
                hint: 'e.g. 50000',
                isRequired: true,
                keyboardType: TextInputType.number,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final amt = double.tryParse(estCtrl.text.trim()) ?? 0;
              if (amt <= 0) {
                _showSnack('Enter a valid estimate > 0.', isError: true);
                return;
              }
              Navigator.pop(ctx);
              setState(() => _isMutating = true);
              try {
                final updated = await _controller.sendPreAuth(claim['id'] as int, estimatedAmount: amt);
                if (!mounted) return;
                setState(() {
                  _selectedClaim = updated;
                  _isMutating = false;
                });
                _showSnack('Pre-auth sent. SLA countdown started.');
              } catch (e) {
                setState(() => _isMutating = false);
                _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, foregroundColor: Colors.white),
            child: const Text('Send Pre-Auth'),
          ),
        ],
      ),
    );
  }

  Future<void> _showPayerResponseDialog(Map<String, dynamic> claim) async {
    String respType = 'Approved';
    String queryType = 'Medical';
    String rejectChoice = 'Self-Pay';
    final appAmtCtrl = TextEditingController(text: (claim['estimated_amount'] ?? 0).toString());
    final queryCtrl = TextEditingController();
    final rejectReasonCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: _buildDialogTitle(ctx, Icons.fact_check_outlined, 'Record Payer Response', subtitle: 'Step 5 • Approved, Query, or Rejected'),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CustomDropdownSearch(
                  label: 'Response Type',
                  requiredMark: true,
                  readOnly: true,
                  dropdownItems: const ['Approved', 'Query', 'Rejected'],
                  value: respType,
                  onChanged: (v) => setD(() => respType = v ?? 'Approved'),
                ),
                const SizedBox(height: 12),
                if (respType == 'Approved')
                  _buildFormInput(
                    controller: appAmtCtrl,
                    label: 'Approved Amount (₹)',
                    hint: 'Approved pre-auth amount',
                    isRequired: true,
                    keyboardType: TextInputType.number,
                  ),
                if (respType == 'Query') ...[
                  CustomDropdownSearch(
                    label: 'Query Type',
                    requiredMark: true,
                    readOnly: true,
                    dropdownItems: const ['Medical', 'Administrative'],
                    value: queryType,
                    onChanged: (v) => setD(() => queryType = v ?? 'Medical'),
                  ),
                  const SizedBox(height: 12),
                  _buildFormInput(
                    controller: queryCtrl,
                    label: 'Payer Query Details',
                    hint: 'Enter exact query from insurer / TPA',
                    isRequired: true,
                    maxLines: 3,
                  ),
                ],
                if (respType == 'Rejected') ...[
                  _buildFormInput(
                    controller: rejectReasonCtrl,
                    label: 'Rejection Reason',
                    hint: 'Reason given by insurer / TPA',
                    isRequired: true,
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),
                  CustomDropdownSearch(
                    label: 'Patient Decision',
                    requiredMark: true,
                    readOnly: true,
                    dropdownItems: const ['Self-Pay', 'Reimbursement', 'Appeal'],
                    value: rejectChoice,
                    onChanged: (v) => setD(() => rejectChoice = v ?? 'Self-Pay'),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(ctx);
                setState(() => _isMutating = true);
                try {
                  final updated = await _controller.recordPayerResponse(claim['id'] as int, {
                    'response_type': respType,
                    if (respType == 'Approved') 'approved_amount': double.tryParse(appAmtCtrl.text.trim()) ?? 0,
                    if (respType == 'Query') 'query_type': queryType,
                    if (respType == 'Query') 'query_text': queryCtrl.text.trim(),
                    if (respType == 'Rejected') 'rejection_reason': rejectReasonCtrl.text.trim(),
                    if (respType == 'Rejected') 'patient_choice_on_reject': rejectChoice,
                  });
                  if (!mounted) return;
                  setState(() {
                    _selectedClaim = updated;
                    _isMutating = false;
                  });
                } catch (e) {
                  setState(() => _isMutating = false);
                  _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, foregroundColor: Colors.white),
              child: const Text('Save Response'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showQueryReplyDialog(int claimId, int queryId, {required bool sendNow, String? existingReply}) async {
    final replyCtrl = TextEditingController(text: existingReply ?? '');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: _buildDialogTitle(ctx, Icons.question_answer_outlined, sendNow ? 'Send Query Reply to Payer' : 'Reply to Medical Query'),
        content: SizedBox(
          width: 440,
          child: _buildFormInput(
            controller: replyCtrl,
            label: 'Reply Text',
            hint: 'Enter medical justification / response',
            isRequired: true,
            maxLines: 3,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              setState(() => _isMutating = true);
              try {
                final updated = await _controller.replyToQuery(
                  claimId,
                  queryId,
                  replyText: replyCtrl.text.trim(),
                  sendToPayer: sendNow,
                );
                if (!mounted) return;
                setState(() {
                  _selectedClaim = updated;
                  _isMutating = false;
                });
              } catch (e) {
                setState(() => _isMutating = false);
                _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, foregroundColor: Colors.white),
            child: Text(sendNow ? 'Send to Payer' : 'Save Reply'),
          ),
        ],
      ),
    );
  }

  Future<void> _showUploadDocDialog(Map<String, dynamic> claim) async {
    final checklist = List<Map<String, dynamic>>.from(claim['checklist'] ?? []);
    String docType = checklist.isNotEmpty ? (checklist.first['document_name']?.toString() ?? 'Patient Photo ID (Aadhaar / PAN)') : 'Patient Photo ID (Aadhaar / PAN)';
    String stage = checklist.isNotEmpty ? (checklist.first['stage']?.toString() ?? 'Registration') : 'Registration';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: _buildDialogTitle(ctx, Icons.upload_file_outlined, 'Upload Claim Document', subtitle: 'Encrypted at rest (DPDP compliant)'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CustomDropdownSearch(
                  label: 'Document Type',
                  requiredMark: true,
                  readOnly: true,
                  dropdownItems: checklist.isNotEmpty
                      ? checklist.map((e) => e['document_name'].toString()).toSet().toList()
                      : const ['Patient Photo ID (Aadhaar / PAN)', 'Insurance Card / Policy Copy', 'Signed Pre-Auth Form', 'Investigation / Lab Reports'],
                  value: docType,
                  onChanged: (v) {
                    if (v != null) {
                      setD(() {
                        docType = v;
                        final match = checklist.firstWhere((e) => e['document_name'] == v, orElse: () => {});
                        if (match.isNotEmpty) stage = match['stage']?.toString() ?? stage;
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton.icon(
              onPressed: () async {
                final picked = await FilePicker.platform.pickFiles(withData: true);
                if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                final f = picked.files.first;
                if (ctx.mounted) Navigator.pop(ctx);
                setState(() => _isMutating = true);
                try {
                  final uploadedUrl = await MediaService.uploadToCloudinary(
                    fileBytes: f.bytes!,
                    fileName: f.name,
                    folder: 'insurance_docs',
                  );
                  if (uploadedUrl == null || uploadedUrl.isEmpty) throw Exception('File upload failed');
                  final updated = await _controller.uploadDocument(claim['id'] as int, {
                    'stage': stage,
                    'document_type': docType,
                    'file_name': f.name,
                    'file_url': uploadedUrl,
                  });
                  if (!mounted) return;
                  setState(() {
                    _selectedClaim = updated;
                    _isMutating = false;
                  });
                  _showSnack('Document uploaded & encrypted.');
                } catch (e) {
                  setState(() => _isMutating = false);
                  _showSnack(e.toString().replaceAll('Exception: ', ''), isError: true);
                }
              },
              icon: const Icon(Icons.attach_file, color: Colors.white),
              label: const Text('Choose File & Upload', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddPayerDialog() async {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    String payerType = 'TPA';
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: _buildDialogTitle(ctx, Icons.business_outlined, 'Add Insurer / TPA / Scheme'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildFormInput(controller: codeCtrl, label: 'Payer Code', hint: 'e.g. HDFC-ERGO', isRequired: true),
                const SizedBox(height: 12),
                _buildFormInput(controller: nameCtrl, label: 'Payer Name', hint: 'e.g. HDFC ERGO Health Insurance', isRequired: true),
                const SizedBox(height: 12),
                CustomDropdownSearch(
                  label: 'Payer Type',
                  requiredMark: true,
                  readOnly: true,
                  dropdownItems: const ['Insurer', 'TPA', 'Govt Scheme'],
                  value: payerType,
                  onChanged: (v) => setD(() => payerType = v ?? 'TPA'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (codeCtrl.text.trim().isEmpty || nameCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                await _controller.createPayer({
                  'payer_code': codeCtrl.text.trim(),
                  'name': nameCtrl.text.trim(),
                  'payer_type': payerType,
                });
                _loadInitial();
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, foregroundColor: Colors.white),
              child: const Text('Save Payer'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showPayerRulesDialog(Map<String, dynamic> payer) async {
    final roomCtrl = TextEditingController(text: (payer['room_rent_limit_per_day'] ?? 5000).toString());
    final icuCtrl = TextEditingController(text: (payer['icu_limit_per_day'] ?? 12000).toString());
    final copayCtrl = TextEditingController(text: (payer['copay_percent'] ?? 0).toString());
    final dedCtrl = TextEditingController(text: (payer['deductible_amount'] ?? 0).toString());

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: _buildDialogTitle(ctx, Icons.rule_outlined, 'Payer Rules & Caps', subtitle: '${payer['name']}'),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFormInput(controller: roomCtrl, label: 'Room Rent Limit / Day (₹)', keyboardType: TextInputType.number),
              const SizedBox(height: 12),
              _buildFormInput(controller: icuCtrl, label: 'ICU Limit / Day (₹)', keyboardType: TextInputType.number),
              const SizedBox(height: 12),
              _buildFormInput(controller: copayCtrl, label: 'Co-Pay (%)', keyboardType: TextInputType.number),
              const SizedBox(height: 12),
              _buildFormInput(controller: dedCtrl, label: 'Deductible (₹)', keyboardType: TextInputType.number),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await _controller.savePayerRules(payer['id'] as int, {
                'room_rent_limit_per_day': double.tryParse(roomCtrl.text.trim()) ?? 0,
                'icu_limit_per_day': double.tryParse(icuCtrl.text.trim()) ?? 0,
                'copay_percent': double.tryParse(copayCtrl.text.trim()) ?? 0,
                'deductible_amount': double.tryParse(dedCtrl.text.trim()) ?? 0,
                'non_payable_items': payer['non_payable_items'] ?? [],
                'enhancement_alert_percent': payer['enhancement_alert_percent'] ?? 80,
              });
              _loadInitial();
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor, foregroundColor: Colors.white),
            child: const Text('Save Rules'),
          ),
        ],
      ),
    );
  }
}
