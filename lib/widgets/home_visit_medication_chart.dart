import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/home_visit_sync_queue_service.dart';
import '../services/home_visit_workspace_service.dart';
import '../utils/app_theme.dart';
import '../utils/home_visit_i18n.dart';

/// Column-wise Medication Administration Chart.
/// Rows = medicines (synced from patient's IPD/OPD prescriptions + manual).
/// Columns = dynamic schedule slots (Morning / Afternoon / Evening / Night / custom).
class HomeVisitMedicationChart extends StatefulWidget {
  final int visitId;
  final bool isReadOnly;
  final Map<String, dynamic> schedule;
  final VoidCallback onUpdated;
  final void Function(String message)? onToast;

  const HomeVisitMedicationChart({
    super.key,
    required this.visitId,
    this.isReadOnly = false,
    required this.schedule,
    required this.onUpdated,
    this.onToast,
  });

  @override
  State<HomeVisitMedicationChart> createState() =>
      _HomeVisitMedicationChartState();
}

class _HomeVisitMedicationChartState extends State<HomeVisitMedicationChart> {
  final HomeVisitWorkspaceService _api = HomeVisitWorkspaceService();
  bool _showHistory = false;
  String? _busyCellKey;

  Color _statusBg(String status) {
    switch (status) {
      case 'Administered':
        return const Color(0xFFDCFCE7);
      case 'Refused':
        return const Color(0xFFFEE2E2);
      case 'Missed':
        return const Color(0xFFFFEDD5);
      case 'Postponed':
        return const Color(0xFFFEF3C7);
      case 'Not Applicable':
        return const Color(0xFFF1F5F9);
      default:
        return Colors.white;
    }
  }

  Color _statusFg(String status) {
    switch (status) {
      case 'Administered':
        return const Color(0xFF166534);
      case 'Refused':
        return const Color(0xFF991B1B);
      case 'Missed':
        return const Color(0xFF9A3412);
      case 'Postponed':
        return const Color(0xFF92400E);
      case 'Not Applicable':
        return const Color(0xFF94A3B8);
      default:
        return const Color(0xFF475569);
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'Administered':
        return Icons.check_box_rounded;
      case 'Refused':
        return Icons.cancel_rounded;
      case 'Missed':
        return Icons.error_outline_rounded;
      case 'Postponed':
        return Icons.schedule_rounded;
      case 'Not Applicable':
        return Icons.remove_rounded;
      default:
        return Icons.check_box_outline_blank_rounded;
    }
  }

  String _formatTime(dynamic raw) {
    if (raw == null) return '';
    try {
      final dt = DateTime.parse(raw.toString()).toLocal();
      return DateFormat('hh:mm a').format(dt);
    } catch (_) {
      return '';
    }
  }

  Future<void> _openSlotStatusDialog({
    required Map<String, dynamic> row,
    required String slot,
    required Map<String, dynamic> slotInfo,
  }) async {
    if (widget.isReadOnly || slotInfo['applicable'] != true) return;

    final medId = row['medicine_id'] as int;
    final medName = (row['medicine_name'] ?? '').toString();
    final dosage = (row['dosage'] ?? '').toString();
    String selectedStatus = (slotInfo['status'] ?? 'Pending').toString();
    if (selectedStatus == 'Pending') selectedStatus = 'Administered';
    final reasonCtrl =
        TextEditingController(text: (slotInfo['reason'] ?? '').toString());
    String? errorMsg;

    final parentLocale = context.hvLocale;
    final result = await showDialog<Map<String, String?>>(
      context: context,
      builder: (ctx) => Localizations.override(
        context: ctx,
        locale: parentLocale,
        child: StatefulBuilder(
          builder: (dCtx, setDState) {
            final needsReason =
                ['Refused', 'Missed', 'Postponed'].contains(selectedStatus);
            return AlertDialog(
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${dCtx.hvMedicine(medName)}${dosage.isNotEmpty ? ' ($dosage)' : ''}',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    '${dCtx.hv('Slot', 'வேளை')}: ${dCtx.hvSlot(slot)}',
                    style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dCtx.hv('Administration Status', 'மருந்து வழங்கல் நிலை'),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final st in [
                          'Administered',
                          'Pending',
                          'Refused',
                          'Missed',
                          'Postponed',
                          'Not Applicable',
                        ])
                          ChoiceChip(
                            label: Text(
                              dCtx.hvMedStatus(st),
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            selected: selectedStatus == st,
                            showCheckmark: false,
                            selectedColor: _statusFg(st),
                            backgroundColor: _statusBg(st),
                            labelStyle: TextStyle(
                              color: selectedStatus == st
                                  ? Colors.white
                                  : _statusFg(st),
                              fontWeight: FontWeight.w600,
                            ),
                            onSelected: (_) => setDState(() {
                              selectedStatus = st;
                              errorMsg = null;
                            }),
                          ),
                      ],
                    ),
                    if (needsReason) ...[
                      const SizedBox(height: 14),
                      Text(
                        dCtx.hv(
                          'Reason (required for $selectedStatus)',
                          'காரணம் (${dCtx.hvMedStatus(selectedStatus)} நிலைக்கு கட்டாயம்)',
                        ),
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppTheme.textPrimaryColor),
                      ),
                      const SizedBox(height: 4),
                      TextField(
                        controller: reasonCtrl,
                        maxLines: 2,
                        decoration: InputDecoration(
                          hintText: dCtx.hv('Enter reason...', 'காரணத்தை உள்ளிடவும்...'),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ],
                    if (errorMsg != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        errorMsg!,
                        style: const TextStyle(
                            fontSize: 12, color: AppTheme.dangerColor),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(dCtx.hv('Cancel', 'ரத்து செய்')),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    if (needsReason && reasonCtrl.text.trim().isEmpty) {
                      setDState(() => errorMsg = dCtx.hv(
                            'Please enter a reason for $selectedStatus.',
                            '${dCtx.hvMedStatus(selectedStatus)} நிலைக்கு காரணத்தை உள்ளிடவும்.',
                          ));
                      return;
                    }
                    Navigator.of(ctx).pop({
                      'status': selectedStatus,
                      'reason': reasonCtrl.text.trim(),
                    });
                  },
                  child: Text(dCtx.hv('Save Dose', 'சேமி')),
                ),
              ],
            );
          },
        ),
      ),
    );

    Future<void>.delayed(
      const Duration(milliseconds: 500),
      reasonCtrl.dispose,
    );
    if (result == null) return;

    final status = result['status']!;
    final reason = result['reason'];
    final cellKey = '${medId}_$slot';
    final eventId =
        HomeVisitSyncQueueService.instance.generateEventId(widget.visitId, 'med');
    final activityAt = DateTime.now().toUtc().toIso8601String();
    final dateStr = (widget.schedule['date'] ?? DateTime.now().toIso8601String())
        .toString()
        .substring(0, 10);

    setState(() => _busyCellKey = cellKey);
    try {
      await _api.logMedicationSlot(
        widget.visitId,
        medicineId: medId,
        medicineName: medName,
        dosage: dosage,
        slotLabel: slot,
        status: status,
        reason: reason,
        administeredDate: dateStr,
        activityAt: activityAt,
        source: 'manual',
        clientEventId: eventId,
      );
      HomeVisitSyncQueueService.instance.markSaved();
      widget.onToast?.call(
        context.hv(
          '$medName ($slot) marked $status.',
          '${context.hvMedicine(medName)} (${context.hvSlot(slot)}) - ${context.hvMedStatus(status)} என குறிக்கப்பட்டது.',
        ),
      );
      widget.onUpdated();
    } catch (e) {
      // Save to offline queue so dose is never lost
      await HomeVisitSyncQueueService.instance.enqueueAction(
        visitId: widget.visitId,
        actionType: 'med_slot',
        payload: {
          'medicine_id': medId,
          'medicine_name': medName,
          'dosage': dosage,
          'slot_label': slot,
          'status': status,
          'reason': reason,
          'administered_date': dateStr,
          'activity_at': activityAt,
          'source': 'manual',
          'client_event_id': eventId,
        },
      );
      widget.onToast?.call(
        context.hv(
          'Saved offline (Pending Sync): $medName ($slot).',
          'ஆஃப்லைனில் சேமிக்கப்பட்டது (ஒத்திசைவு நிலுவை): ${context.hvMedicine(medName)} (${context.hvSlot(slot)}).',
        ),
      );
    } finally {
      if (mounted) setState(() => _busyCellKey = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final columns = List<String>.from(
      widget.schedule['columns'] ?? ['Morning', 'Afternoon', 'Night'],
    );
    final rows = widget.schedule['rows'] is List
        ? List<Map<String, dynamic>>.from(
            (widget.schedule['rows'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];
    final history = widget.schedule['history'] is List
        ? List<Map<String, dynamic>>.from(
            (widget.schedule['history'] as List).whereType<Map>())
        : <Map<String, dynamic>>[];

    if (rows.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.medication_outlined,
              size: 22,
              color: Color(0xFF64748B),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                context.hv(
                  'No doctor-prescribed tablets found for this patient yet. Once the doctor prescribes medicines during consultation, they will automatically appear here to mark Given / Not Given.',
                  'இந்த நோயாளிக்கு மருத்துவர் பரிந்துரைத்த மாத்திரைகள் இன்னும் இல்லை. ஆலோசனையின்போது மருத்துவர் மருந்துகளைப் பரிந்துரைத்தவுடன், அவை இங்கே தானாகத் தோன்றும் — வழங்கப்பட்டது / வழங்கப்படவில்லை எனக் குறிக்கலாம்.',
                ),
                style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Legend row
        Wrap(
          spacing: 10,
          runSpacing: 6,
          children: [
            for (final st in [
              'Administered',
              'Pending',
              'Refused',
              'Missed',
              'Postponed',
            ])
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_statusIcon(st), size: 14, color: _statusFg(st)),
                  const SizedBox(width: 4),
                  Text(
                    context.hvMedStatus(st),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _statusFg(st),
                    ),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 10),

        // Responsive Medication Matrix: Card + Wrap on mobile (no horizontal scroll), Table on desktop
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 600) {
              return Column(
                children: [
                  for (final row in rows)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.hvMedicine('${row['medicine_name'] ?? ''}'),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimaryColor,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if ((row['dosage'] ?? '').toString().isNotEmpty)
                                Text(
                                  row['dosage'].toString(),
                                  style: const TextStyle(
                                      fontSize: 11, color: Color(0xFF475569)),
                                ),
                              if ((row['frequency'] ?? '')
                                  .toString()
                                  .isNotEmpty)
                                Text(
                                  '• ${row['frequency']}',
                                  style: const TextStyle(
                                      fontSize: 11, color: Color(0xFF475569)),
                                ),
                              if (row['source_type'] == 'ipd_prescription' ||
                                  row['source_type'] == 'opd_consultation')
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE0F2FE),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    row['source_type'] == 'ipd_prescription'
                                        ? context.hv('IPD Rx', 'IPD Rx')
                                        : context.hv('Doctor Rx', 'மருத்துவர் Rx'),
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.primaryColor,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final col in columns)
                                _buildMobileSlotChip(row, col),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              );
            }
            return Container(
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFE2E8F0)),
                borderRadius: BorderRadius.circular(10),
              ),
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Table(
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              columnWidths: {
                0: const FixedColumnWidth(230),
                for (int i = 0; i < columns.length; i++)
                  i + 1: const FixedColumnWidth(120),
              },
              border: const TableBorder(
                horizontalInside: BorderSide(color: Color(0xFFE2E8F0)),
                verticalInside: BorderSide(color: Color(0xFFE2E8F0)),
              ),
              children: [
                // Header Row
                TableRow(
                  decoration: const BoxDecoration(color: Color(0xFFF1F5F9)),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        context.hv(
                          'Medicine / Dosage / Frequency',
                          'மருந்து / அளவு / வேளை',
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                    ),
                    for (final col in columns)
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Text(
                          context.hvSlot(col),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                      ),
                  ],
                ),

                // Medicine Rows
                for (final row in rows)
                  TableRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.hvMedicine('${row['medicine_name'] ?? ''}'),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimaryColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Wrap(
                              spacing: 6,
                              runSpacing: 2,
                              children: [
                                if ((row['dosage'] ?? '').toString().isNotEmpty)
                                  Text(
                                    row['dosage'].toString(),
                                    style: const TextStyle(
                                        fontSize: 11, color: Color(0xFF475569)),
                                  ),
                                if ((row['frequency'] ?? '')
                                    .toString()
                                    .isNotEmpty)
                                  Text(
                                    '• ${row['frequency']}',
                                    style: const TextStyle(
                                        fontSize: 11, color: Color(0xFF475569)),
                                  ),
                                if (row['source_type'] == 'ipd_prescription' ||
                                    row['source_type'] == 'opd_consultation')
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE0F2FE),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      row['source_type'] == 'ipd_prescription'
                                          ? context.hv('IPD Rx', 'IPD Rx')
                                          : context.hv('Doctor Rx', 'மருத்துவர் Rx'),
                                      style: const TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.primaryColor,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      for (final col in columns)
                        _buildSlotCell(row, col),
                    ],
                  ),
              ],
            ),
          ),
        );
          },
        ),

        // Administration History Accordion
        if (history.isNotEmpty) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => setState(() => _showHistory = !_showHistory),
            icon: Icon(
              _showHistory ? Icons.expand_less : Icons.history_rounded,
              size: 16,
            ),
            label: Text(
              _showHistory
                  ? context.hv('Hide Administration History', 'மருந்து வழங்கல் வரலாற்றை மறை')
                  : context.hv(
                      'View Administration History (${history.length})',
                      'மருந்து வழங்கல் வரலாறு (${history.length})',
                    ),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          if (_showHistory)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: history.take(15).map((h) {
                  final st = (h['status'] ??
                          (h['is_administered'] == true
                              ? 'Administered'
                              : 'Pending'))
                      .toString();
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Icon(_statusIcon(st), size: 15, color: _statusFg(st)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${h['medicine_name'] != null && h['medicine_name'].toString().trim().isNotEmpty ? context.hvMedicine(h['medicine_name'].toString()) : context.hv('Medicine', 'மருந்து')} (${context.hvSlot((h['slot_label'] ?? '').toString())}) — ${context.hvMedStatus(st)}${h['reason'] != null && h['reason'].toString().isNotEmpty ? ' • ${h['reason']}' : ''}',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                        Text(
                          '${h['nurse_name'] != null && h['nurse_name'].toString().trim().isNotEmpty ? context.hvName(h['nurse_name'].toString(), showBoth: false) : ''} ${_formatTime(h['activity_at'] ?? h['administered_at'])}',
                          style: const TextStyle(
                              fontSize: 10.5, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildMobileSlotChip(Map<String, dynamic> row, String col) {
    final slotsMap = row['slots'] is Map
        ? Map<String, dynamic>.from(row['slots'])
        : <String, dynamic>{};
    final info = slotsMap[col] is Map
        ? Map<String, dynamic>.from(slotsMap[col])
        : <String, dynamic>{'applicable': false, 'status': 'Not Applicable'};
    final applicable = info['applicable'] == true;
    if (!applicable) return const SizedBox.shrink();

    final status = (info['status'] ?? 'Pending').toString();
    final cellKey = '${row['medicine_id']}_$col';
    final isBusy = _busyCellKey == cellKey;
    final timeStr = _formatTime(info['activity_at']);

    return InkWell(
      onTap: (widget.isReadOnly || isBusy)
          ? null
          : () => _openSlotStatusDialog(
                row: row,
                slot: col,
                slotInfo: info,
              ),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: _statusBg(status),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _statusFg(status).withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isBusy)
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Icon(_statusIcon(status), size: 15, color: _statusFg(status)),
            const SizedBox(width: 5),
            Text(
              '${context.hvSlot(col)}: ${context.hvMedStatus(status)}${timeStr.isNotEmpty ? ' ($timeStr)' : ''}',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: _statusFg(status),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSlotCell(Map<String, dynamic> row, String col) {
    final slotsMap = row['slots'] is Map
        ? Map<String, dynamic>.from(row['slots'])
        : <String, dynamic>{};
    final info = slotsMap[col] is Map
        ? Map<String, dynamic>.from(slotsMap[col])
        : <String, dynamic>{'applicable': false, 'status': 'Not Applicable'};
    final applicable = info['applicable'] == true;
    final status = (info['status'] ?? 'Pending').toString();
    final cellKey = '${row['medicine_id']}_$col';
    final isBusy = _busyCellKey == cellKey;
    final timeStr = _formatTime(info['activity_at']);
    final nurseName = (info['nurse_name'] ?? '').toString();

    if (!applicable) {
      return Container(
        height: 58,
        color: const Color(0xFFF8FAFC),
        child: const Center(
          child: Text('—', style: TextStyle(color: Color(0xFFCBD5E1))),
        ),
      );
    }

    return Tooltip(
      message: [
        context.hvMedStatus(status),
        if (timeStr.isNotEmpty) '${context.hv('Time', 'நேரம்')}: $timeStr',
        if (nurseName.isNotEmpty)
          '${context.hv('By', 'பதிவிட்டவர்')}: ${context.hvName(nurseName)}',
        if ((info['reason'] ?? '').toString().isNotEmpty)
          '${context.hv('Reason', 'காரணம்')}: ${info['reason']}',
        if (!widget.isReadOnly) context.hv('Tap to update', 'புதுப்பிக்கத் தட்டவும்'),
      ].join('\n'),
      child: InkWell(
        onTap: (widget.isReadOnly || isBusy)
            ? null
            : () => _openSlotStatusDialog(
                  row: row,
                  slot: col,
                  slotInfo: info,
                ),
        child: Container(
          height: 58,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          color: _statusBg(status),
          child: isBusy
              ? const Center(
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(_statusIcon(status),
                        size: 20, color: _statusFg(status)),
                    if (timeStr.isNotEmpty)
                      Text(
                        timeStr,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: _statusFg(status),
                        ),
                      )
                    else if (status != 'Pending')
                      Text(
                        context.hvMedStatus(status),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: _statusFg(status),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}
