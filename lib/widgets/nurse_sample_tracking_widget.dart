import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../controllers/lab_controller.dart';
import '../providers/auth_provider.dart';
import '../utils/app_theme.dart';
import 'custom_dropdown_search.dart';

/// Nurse-side Patient Lab Test Barcode Tracking, Sample Collection & Label Printing View.
class NurseSampleTrackingWidget extends StatefulWidget {
  final bool isMobile;

  const NurseSampleTrackingWidget({super.key, this.isMobile = false});

  @override
  State<NurseSampleTrackingWidget> createState() =>
      _NurseSampleTrackingWidgetState();
}

class _NurseSampleTrackingWidgetState extends State<NurseSampleTrackingWidget> {
  final LabController _labController = LabController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _barcodeScanController = TextEditingController();

  List<Map<String, dynamic>> _samples = [];
  bool _isLoading = true;
  bool _isMutating = false;
  String? _error;

  String _stageFilter = 'All';
  String _sourceFilter = 'All';
  String _searchQuery = '';
  bool _groupByPatient = true;
  int? _highlightedRequestId;

  static const List<String> _stageFilters = [
    'All',
    'Fees Payment Pending',
    'Sample Collection Pending',
    'Sample Collected',
    'Sample Received',
    'Sample Verified',
    'Process Started',
    'Completed',
    'Sample Rejected',
  ];

  @override
  void initState() {
    super.initState();
    _fetchSamples();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _barcodeScanController.dispose();
    super.dispose();
  }

  Future<void> _fetchSamples() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final rows = await _labController.fetchLabSamples();
      if (!mounted) return;
      setState(() {
        _samples = rows;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  String _effectiveStage(Map<String, dynamic> s) {
    final raw = (s['sample_status'] ?? '').toString().trim();
    switch (raw) {
      case 'Fees Payment Pending':
      case 'Payment Pending':
        return 'Fees Payment Pending';
      case 'Ordered':
      case 'Barcode Generated':
      case 'Sample Collection Pending':
      case 'Sample Collection Started':
      case '':
        final status = (s['status'] ?? '').toString().trim();
        if (status == 'Completed') return 'Completed';
        if (status == 'Process Started' || status == 'In Progress') return 'Process Started';
        if (status == 'Sample Verified') return 'Sample Verified';
        if (status == 'Sample Received') return 'Sample Received';
        if (status == 'Sample Collected') return 'Sample Collected';
        if (status == 'Fees Payment Pending') return 'Fees Payment Pending';
        return 'Sample Collection Pending';
      case 'Collected':
      case 'Sample Collected':
        return 'Sample Collected';
      case 'In Transit':
      case 'Sample Dispatched to Lab':
      case 'Received in Lab':
      case 'Sample Received':
        return 'Sample Received';
      case 'Sample Accepted':
      case 'Process Started':
      case 'Processing':
      case 'Processing Started':
      case 'Processing Completed':
      case 'Result Entered':
        return 'Process Started';
      case 'Completed':
      case 'Report Verified':
      case 'Report Finalized':
        return 'Completed';
      case 'Rejected':
      case 'Sample Rejected':
        return 'Sample Rejected';
      default:
        return raw;
    }
  }

  Color _stageColor(String stage) {
    switch (stage) {
      case 'Completed':
        return const Color(0xFF16A34A);
      case 'Process Started':
        return const Color(0xFF7C3AED);
      case 'Sample Received':
      case 'Sample Verified':
        return const Color(0xFF0284C7);
      case 'Sample Collected':
        return AppTheme.secondaryColor;
      case 'Fees Payment Pending':
        return const Color(0xFFD97706);
      case 'Sample Collection Pending':
        return AppTheme.primaryColor;
      case 'Sample Rejected':
        return Colors.red;
      default:
        return Colors.blueGrey;
    }
  }

  Future<void> _lookupBarcode() async {
    final code = _barcodeScanController.text.trim();
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter or scan a test barcode (e.g. SMP-20261210-00001)',
          ),
          backgroundColor: AppTheme.primaryColor,
        ),
      );
      return;
    }
    setState(() => _isMutating = true);
    try {
      final res = await _labController.lookupBarcodeDetails(code);
      if (!mounted) return;
      final scanType = (res['scan_type'] ?? 'sample').toString();
      final pt = res['patient'] is Map
          ? Map<String, dynamic>.from(res['patient'])
          : null;
      final found = res['data'] is Map
          ? Map<String, dynamic>.from(res['data'])
          : null;
      final id = found != null
          ? (found['id'] is int
                ? found['id'] as int
                : int.tryParse(found['id']?.toString() ?? ''))
          : null;
      final filterText = scanType == 'patient'
          ? (pt?['patient_id']?.toString() ?? pt?['name']?.toString() ?? code)
          : code;
      setState(() {
        _stageFilter = 'All';
        _sourceFilter = 'All';
        _searchQuery = filterText.toLowerCase();
        _searchController.text = filterText;
        _highlightedRequestId = id;
        _isMutating = false;
      });
      final msg = scanType == 'patient'
          ? 'Patient Scanned: ${pt?['name'] ?? 'Patient'} (${pt?['patient_id'] ?? code}) • ${(res['matches'] as List?)?.length ?? 0} Lab Order(s)'
          : 'Sample Scanned: ${found?['sample_barcode'] ?? ''} — ${found?['patient_name'] ?? 'Patient'} (${found?['test_name'] ?? ''})';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: Colors.green),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isMutating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _updateStage(
    Map<String, dynamic> sample,
    String nextStage,
  ) async {
    final reqId = sample['id'] is int
        ? sample['id'] as int
        : int.tryParse(sample['id']?.toString() ?? '');
    if (reqId == null) return;

    final user = Provider.of<AuthProvider>(context, listen: false).user;
    final actorName = user?.fullname ?? 'Nurse';
    final isIpd =
        (sample['order_source'] ?? '').toString().toUpperCase() == 'IPD';
    final location = nextStage == 'In Transit'
        ? 'Specimen Transport to Lab'
        : isIpd
        ? 'Ward / Bedside'
        : 'Phlebotomy / Nursing Station';

    setState(() => _isMutating = true);
    try {
      final updated = await _labController.updateSampleTracking(
        requestId: reqId,
        sampleStatus: nextStage,
        sampleLocation: location,
        collectedBy: nextStage == 'Collected' ? actorName : null,
        actorName: actorName,
        notes: nextStage == 'Collected'
            ? 'Sample collected and labeled by $actorName'
            : 'Dispatched to laboratory by $actorName',
      );
      if (!mounted) return;
      setState(() {
        final idx = _samples.indexWhere((s) => s['id'] == reqId);
        if (idx >= 0) {
          _samples[idx] = updated;
        }
        _highlightedRequestId = reqId;
        _isMutating = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${sample['test_name'] ?? 'Sample'} marked as "$nextStage"',
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isMutating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update sample: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalCount = _samples.length;
    final readyToCollectCount = _samples.where((s) {
      final st = _effectiveStage(s);
      return st == 'Ordered' || st == 'Barcode Generated';
    }).length;
    final collectedOrTransitCount = _samples.where((s) {
      final st = _effectiveStage(s);
      return st == 'Collected' || st == 'In Transit';
    }).length;
    final inLabOrDoneCount = _samples.where((s) {
      final st = _effectiveStage(s);
      return st == 'Received in Lab' || st == 'Processing' || st == 'Completed';
    }).length;

    final filtered = _samples.where((s) {
      final st = _effectiveStage(s);
      if (_stageFilter != 'All' && st != _stageFilter) return false;
      final src = (s['order_source'] ?? 'OPD').toString().toUpperCase();
      if (_sourceFilter != 'All' && src != _sourceFilter) return false;
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery;
        final barcode = (s['sample_barcode'] ?? '').toString().toLowerCase();
        final pt = (s['patient_name'] ?? '').toString().toLowerCase();
        final pid = (s['patient_display_id'] ?? '').toString().toLowerCase();
        final test = (s['test_name'] ?? '').toString().toLowerCase();
        final ward = (s['ward_type'] ?? '').toString().toLowerCase();
        if (!barcode.contains(q) &&
            !pt.contains(q) &&
            !pid.contains(q) &&
            !test.contains(q) &&
            !ward.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList();

    // Group filtered samples by patient_display_id / patient_name
    final Map<String, List<Map<String, dynamic>>> groupedByPatient = {};
    for (final s in filtered) {
      final pid =
          (s['patient_display_id'] ??
                  s['patient_id'] ??
                  s['patient_name'] ??
                  'Unknown')
              .toString();
      groupedByPatient.putIfAbsent(pid, () => []).add(s);
    }

    return RefreshIndicator(
      onRefresh: _fetchSamples,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(widget.isMobile ? 14 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Patient Lab Test Barcodes & Sample Collection',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Track each patient\'s ordered lab tests, unique specimen barcodes, collect samples, and print labels.',
                        style: TextStyle(
                          color: AppTheme.getTextSecondaryColor(context),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: _isLoading ? null : _fetchSamples,
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: const Text('Refresh'),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // KPI Row
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth > 860 ? 4 : 2;
                const spacing = 12.0;
                final tileW =
                    (constraints.maxWidth - spacing * (cols - 1)) / cols;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    _kpiTile(
                      tileW,
                      'Total Test Barcodes',
                      '$totalCount',
                      Icons.qr_code_2,
                      AppTheme.primaryColor,
                    ),
                    _kpiTile(
                      tileW,
                      'Ready for Collection',
                      '$readyToCollectCount',
                      Icons.science_outlined,
                      const Color(0xFFD97706),
                    ),
                    _kpiTile(
                      tileW,
                      'Collected / In Transit',
                      '$collectedOrTransitCount',
                      Icons.local_shipping_outlined,
                      AppTheme.secondaryColor,
                    ),
                    _kpiTile(
                      tileW,
                      'In Lab / Completed',
                      '$inLabOrDoneCount',
                      Icons.check_circle_outline,
                      const Color(0xFF16A34A),
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 16),

            // Barcode Lookup + Search + Filters Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: widget.isMobile ? double.infinity : 300,
                        child: TextField(
                          controller: _barcodeScanController,
                          onSubmitted: (_) => _lookupBarcode(),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: 'Scan or enter barcode (SMP-...)',
                            prefixIcon: const Icon(
                              Icons.qr_code_scanner,
                              size: 18,
                            ),
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.search, size: 18),
                              tooltip: 'Find Barcode',
                              onPressed: _isMutating ? null : _lookupBarcode,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: widget.isMobile ? double.infinity : 280,
                        child: TextField(
                          controller: _searchController,
                          onChanged: (v) => setState(
                            () => _searchQuery = v.trim().toLowerCase(),
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText:
                                'Filter by patient name, ID, test, ward...',
                            prefixIcon: const Icon(Icons.search, size: 18),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.close, size: 16),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() {
                                        _searchQuery = '';
                                        _highlightedRequestId = null;
                                      });
                                    },
                                  )
                                : null,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: widget.isMobile ? double.infinity : 220,
                        child: CustomDropdownSearch(
                          label: '',
                          hint: 'Source Filter',
                          height: 40,
                          readOnly: true,
                          dropdownMap: const {
                            'All': 'All Sources (OPD & IPD)',
                            'OPD': 'OPD Only',
                            'IPD': 'IPD Only',
                          },
                          value: _sourceFilter,
                          onChanged: (v) {
                            if (v != null) setState(() => _sourceFilter = v);
                          },
                        ),
                      ),
                      FilterChip(
                        label: const Text('Group by Patient'),
                        selected: _groupByPatient,
                        onSelected: (v) => setState(() => _groupByPatient = v),
                        selectedColor: AppTheme.primaryColor.withValues(
                          alpha: 0.14,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _stageFilters.map((st) {
                        final selected = _stageFilter == st;
                        final count = st == 'All'
                            ? _samples.length
                            : _samples
                                  .where((s) => _effectiveStage(s) == st)
                                  .length;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text('$st ($count)'),
                            selected: selected,
                            onSelected: (_) =>
                                setState(() => _stageFilter = st),
                            selectedColor: AppTheme.primaryColor,
                            labelStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: selected
                                  ? Colors.white
                                  : AppTheme.textPrimaryColor,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Error loading barcodes: $_error',
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              )
            else if (filtered.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderColor),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.qr_code_2_outlined,
                      size: 48,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'No patient lab test barcodes found for the current filter.',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              )
            else if (_groupByPatient)
              ...groupedByPatient.entries.map(
                (entry) => _buildPatientGroupCard(entry.key, entry.value),
              )
            else
              ...filtered.map(
                (s) => _buildTestBarcodeRow(s, showPatientHeader: true),
              ),
          ],
        ),
      ),
    );
  }

  Widget _kpiTile(
    double width,
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.textSecondaryColor,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPatientGroupCard(
    String patientKey,
    List<Map<String, dynamic>> tests,
  ) {
    final first = tests.first;
    final patientName = (first['patient_name'] ?? 'Patient').toString();
    final patientDisplayId = (first['patient_display_id'] ?? patientKey)
        .toString();
    final age = first['patient_age']?.toString() ?? '';
    final gender = first['patient_gender']?.toString() ?? '';
    final source = (first['order_source'] ?? 'OPD').toString().toUpperCase();
    final ward = (first['ward_type'] ?? '').toString();
    final bed = (first['bed_number'] ?? '').toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Patient Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withValues(alpha: 0.05),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(14),
              ),
              border: Border(
                bottom: BorderSide(
                  color: AppTheme.borderColor.withValues(alpha: 0.7),
                ),
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppTheme.primaryColor.withValues(
                    alpha: 0.14,
                  ),
                  child: Text(
                    patientName.isNotEmpty ? patientName[0].toUpperCase() : 'P',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            patientName,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: AppTheme.borderColor),
                            ),
                            child: Text(
                              patientDisplayId,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: source == 'IPD'
                                  ? Colors.indigo.shade50
                                  : Colors.teal.shade50,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              source == 'IPD' && ward.isNotEmpty
                                  ? 'IPD • $ward${bed.isNotEmpty ? ' ($bed)' : ''}'
                                  : source,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: source == 'IPD'
                                    ? Colors.indigo
                                    : Colors.teal,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (age.isNotEmpty || gender.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            [
                              if (age.isNotEmpty) '${age}Y',
                              if (gender.isNotEmpty) gender,
                            ].join(' • '),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondaryColor,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${tests.length} Test${tests.length == 1 ? '' : 's'}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Tests for this patient
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: tests
                  .map((t) => _buildTestBarcodeRow(t, showPatientHeader: false))
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTestBarcodeRow(
    Map<String, dynamic> sample, {
    required bool showPatientHeader,
  }) {
    final stage = _effectiveStage(sample);
    final stageCol = _stageColor(stage);
    final testName = (sample['test_name'] ?? 'Lab Test').toString();
    final sampleType = (sample['sample_type'] ?? 'Serum').toString();
    final containerType = (sample['container_type'] ?? 'Standard Tube')
        .toString();
    final doctorName = (sample['doctor_name'] ?? 'Doctor').toString();
    final collectedBy = (sample['collected_by'] ?? '').toString();
    final isHighlighted =
        _highlightedRequestId != null && sample['id'] == _highlightedRequestId;

    String orderedStr = '--';
    if (sample['created_at'] != null) {
      final dt = DateTime.tryParse(sample['created_at'].toString());
      if (dt != null)
        orderedStr = DateFormat('dd MMM yyyy, hh:mm a').format(dt.toLocal());
    }

    final isPending =
        stage == 'Ordered' ||
        stage == 'Barcode Generated' ||
        stage == 'Sample Collection Pending' ||
        stage == 'Rejected' ||
        stage == 'Sample Rejected';
    final isStarted = stage == 'Sample Collection Started';
    final canCollect = isPending || isStarted;
    final canDispatch = stage == 'Collected' || stage == 'Sample Collected';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isHighlighted
            ? AppTheme.primaryColor.withValues(alpha: 0.05)
            : AppTheme.backgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isHighlighted ? AppTheme.primaryColor : AppTheme.borderColor,
          width: isHighlighted ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showPatientHeader) ...[
            Text(
              '${sample['patient_name'] ?? 'Patient'} (${sample['patient_display_id'] ?? '--'}) • ${sample['order_source'] ?? 'OPD'}',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 6),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            testName,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: stageCol.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            stage,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: stageCol,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$sampleType • $containerType',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondaryColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Dr. $doctorName • Ordered: $orderedStr',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textSecondaryColor,
                      ),
                    ),
                    if (collectedBy.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'Collected by: $collectedBy',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.secondaryColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (isPending)
                OutlinedButton.icon(
                  onPressed: _isMutating
                      ? null
                      : () => _updateStage(sample, 'Sample Collection Started'),
                  icon: const Icon(Icons.play_arrow_rounded, size: 16),
                  label: const Text(
                    'Start Collection',
                    style: TextStyle(fontSize: 12),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primaryColor,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    minimumSize: const Size(0, 34),
                  ),
                ),
              if (canCollect)
                ElevatedButton.icon(
                  onPressed: _isMutating
                      ? null
                      : () => _updateStage(sample, 'Sample Collected'),
                  icon: const Icon(
                    Icons.biotech_outlined,
                    size: 16,
                    color: Colors.white,
                  ),
                  label: Text(
                    (stage == 'Rejected' || stage == 'Sample Rejected')
                        ? 'Recollect Sample'
                        : 'Collect Sample',
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.secondaryColor,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: const Size(0, 34),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              if (canDispatch)
                ElevatedButton.icon(
                  onPressed: _isMutating
                      ? null
                      : () => _updateStage(sample, 'Sample Dispatched to Lab'),
                  icon: const Icon(
                    Icons.local_shipping_outlined,
                    size: 16,
                    color: Colors.white,
                  ),
                  label: const Text(
                    'Dispatch to Lab',
                    style: TextStyle(color: Colors.white, fontSize: 12),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD97706),
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: const Size(0, 34),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
