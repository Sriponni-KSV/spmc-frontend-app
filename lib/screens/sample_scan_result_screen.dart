import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../controllers/lab_controller.dart';
import '../utils/app_theme.dart';
import '../utils/receipt_printer.dart';
import '../widgets/sample_barcode_widget.dart';

/// Public-friendly Specimen & Lab Result Viewer opened via Google Lens / QR scan (`/scan/:barcode`).
class SampleScanResultScreen extends StatefulWidget {
  final String barcode;

  const SampleScanResultScreen({
    super.key,
    required this.barcode,
  });

  @override
  State<SampleScanResultScreen> createState() => _SampleScanResultScreenState();
}

class _SampleScanResultScreenState extends State<SampleScanResultScreen> {
  final LabController _labController = LabController();
  late final TextEditingController _searchController;

  Map<String, dynamic>? _sample;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.barcode);
    _loadBarcode(widget.barcode);
  }

  @override
  void didUpdateWidget(covariant SampleScanResultScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.barcode != widget.barcode) {
      _searchController.text = widget.barcode;
      _loadBarcode(widget.barcode);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadBarcode(String code) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _isLoading = false;
        _error = 'No specimen barcode provided.';
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final found = await _labController.lookupSampleByBarcode(trimmed);
      if (!mounted) return;
      setState(() {
        _sample = found;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _sample = null;
        _isLoading = false;
      });
    }
  }

  List<Map<String, dynamic>> _parseResults(dynamic raw) {
    if (raw == null) return [];
    if (raw is List) {
      return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        }
      } catch (_) {}
    }
    return [];
  }

  List<Map<String, dynamic>> _parseHistory(dynamic raw) {
    if (raw == null) return [];
    if (raw is List) {
      return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        }
      } catch (_) {}
    }
    return [];
  }

  Color _stageColor(String stage) {
    switch (stage) {
      case 'Completed':
        return const Color(0xFF16A34A);
      case 'Processing':
        return const Color(0xFF7C3AED);
      case 'Received in Lab':
        return const Color(0xFF0284C7);
      case 'In Transit':
        return const Color(0xFFD97706);
      case 'Collected':
        return AppTheme.secondaryColor;
      case 'Barcode Generated':
        return AppTheme.primaryColor;
      default:
        return Colors.blueGrey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.qr_code_scanner, color: AppTheme.primaryColor, size: 20),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Sri Ponni Medical Centre',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor),
                  ),
                  Text(
                    'Specimen Barcode & Lab Result Lookup',
                    style: TextStyle(fontSize: 11.5, color: AppTheme.textSecondaryColor),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => _loadBarcode(_searchController.text),
            icon: const Icon(Icons.refresh_rounded, color: AppTheme.primaryColor),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Quick Barcode Search Bar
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
                          onSubmitted: _loadBarcode,
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: 'Enter or scan specimen barcode (SMP-...)',
                            prefixIcon: const Icon(Icons.qr_code_2, size: 20),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: () => _loadBarcode(_searchController.text),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        child: const Text('Lookup'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                if (_isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 64),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.error_outline, size: 42, color: Colors.red.shade400),
                        const SizedBox(height: 10),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.red),
                        ),
                      ],
                    ),
                  )
                else if (_sample != null)
                  _buildSampleDetails(_sample!),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSampleDetails(Map<String, dynamic> sample) {
    final barcode = (sample['sample_barcode'] ?? 'SMP-${sample['id']}').toString();
    final stage = (sample['sample_status'] ?? 'Barcode Generated').toString();
    final reqStatus = (sample['status'] ?? 'Pending').toString();
    final stageCol = _stageColor(stage);
    final results = _parseResults(sample['result_details']);
    final history = _parseHistory(sample['sample_tracking_history']).reversed.toList();
    final verifiedBy = (sample['verified_by_name'] ?? sample['processed_by_name'] ?? '').toString().trim();
    final remarks = (sample['remarks'] ?? '').toString().trim();
    final isCompleted = reqStatus == 'Completed';
    final pdfUrl = '${_labController.baseUrl}/lab/requests/${sample['id']}/pdf';

    String orderedStr = '--';
    if (sample['created_at'] != null) {
      final dt = DateTime.tryParse(sample['created_at'].toString());
      if (dt != null) orderedStr = DateFormat('dd MMM yyyy, hh:mm a').format(dt.toLocal());
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Main Specimen & Patient Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.45), width: 1.5),
            boxShadow: AppTheme.cardShadow,
          ),
          child: Column(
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
                          (sample['test_name'] ?? 'Lab Test').toString(),
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${sample['patient_name'] ?? 'Patient'} • ${sample['patient_display_id'] ?? '--'}',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.textPrimaryColor),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${sample['order_source'] ?? 'OPD'}${(sample['ward_type'] ?? '').toString().isNotEmpty ? ' • ${sample['ward_type']} (${sample['bed_number'] ?? ''})' : ''} • Ordered: $orderedStr',
                          style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: stageCol.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      stage,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: stageCol),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  if ((sample['patient_age'] ?? '').toString().trim().isNotEmpty)
                    _infoPill('Age', '${sample['patient_age']} Yrs'),
                  if ((sample['patient_gender'] ?? '').toString().trim().isNotEmpty)
                    _infoPill('Gender', sample['patient_gender'].toString()),
                  if ((sample['patient_phone'] ?? '').toString().trim().isNotEmpty)
                    _infoPill('Mobile', sample['patient_phone'].toString()),
                  if ((sample['department'] ?? '').toString().trim().isNotEmpty)
                    _infoPill('Department', sample['department'].toString()),
                  _infoPill('Sample', (sample['sample_type'] ?? 'Serum').toString()),
                  _infoPill('Container', (sample['container_type'] ?? 'Standard Tube').toString()),
                  _infoPill('Doctor', 'Dr. ${sample['doctor_name'] ?? '--'}'),
                  if ((sample['collected_by'] ?? '').toString().trim().isNotEmpty)
                    _infoPill('Collected By', sample['collected_by'].toString()),
                ],
              ),
              const SizedBox(height: 14),
              Code128BarcodeWidget(data: barcode, height: 48),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => printSampleBarcodeLabel(context: context, sample: sample),
                    icon: const Icon(Icons.print_outlined, size: 17),
                    label: const Text('Print Label'),
                  ),
                  if (isCompleted)
                    ElevatedButton.icon(
                      onPressed: () => launchUrl(Uri.parse(pdfUrl), mode: LaunchMode.externalApplication),
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 17, color: Colors.white),
                      label: const Text('Open PDF Report', style: TextStyle(color: Colors.white)),
                      style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryColor),
                    ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Lab Results Section
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.assignment_turned_in_outlined, size: 18, color: AppTheme.primaryColor),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Investigation Results',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (isCompleted && verifiedBy.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        'Verified by $verifiedBy',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.green),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (results.isEmpty)
                Text(
                  isCompleted
                      ? 'Report completed. Click "Open PDF Report" above to view the full document.'
                      : 'Results are not published yet (Current status: $reqStatus).',
                  style: const TextStyle(fontSize: 13, color: AppTheme.textSecondaryColor),
                )
              else
                Column(
                  children: results.map((r) {
                    final param = (r['parameter'] ?? r['name'] ?? '--').toString();
                    final val = (r['value'] ?? r['result'] ?? '--').toString();
                    final unit = (r['unit'] ?? '').toString();
                    final ref = (r['reference_range'] ?? r['normal_range'] ?? '--').toString();
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppTheme.backgroundColor,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTheme.borderColor),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Text(param, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text('$val ${unit.isNotEmpty ? unit : ''}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.primaryColor)),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text('Ref: $ref', style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor)),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              if (remarks.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Remarks: $remarks', style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondaryColor)),
              ],
            ],
          ),
        ),

        if (history.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Chain of Custody Timeline',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                ...history.map((ev) {
                  String ts = '';
                  if (ev['timestamp'] != null) {
                    final dt = DateTime.tryParse(ev['timestamp'].toString());
                    if (dt != null) ts = DateFormat('dd MMM, hh:mm a').format(dt.toLocal());
                  }
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.check_circle, size: 16, color: AppTheme.primaryColor),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${ev['status'] ?? 'Updated'} • ${ev['location'] ?? ''}',
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                              Text(
                                '${ev['actor'] ?? ''}${ts.isNotEmpty ? ' • $ts' : ''}${(ev['notes'] ?? '').toString().isNotEmpty ? ' — ${ev['notes']}' : ''}',
                                style: const TextStyle(fontSize: 12, color: AppTheme.textSecondaryColor),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _infoPill(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.backgroundColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Text(
        '$label: $value',
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
      ),
    );
  }
}
