import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../utils/app_theme.dart';
import '../utils/barcode_encoder.dart';
import '../utils/receipt_printer.dart';

/// Renders a crisp, scannable ISO-15417 Code 128B barcode using CustomPainter.
class Code128BarcodeWidget extends StatelessWidget {
  final String data;
  final double height;
  final bool showText;
  final Color barColor;
  final Color backgroundColor;

  const Code128BarcodeWidget({
    super.key,
    required this.data,
    this.height = 56,
    this.showText = true,
    this.barColor = const Color(0xFF0F172A),
    this.backgroundColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    final widths = Code128Encoder.encodeWidths(data);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderColor.withValues(alpha: 0.6)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: height,
            width: double.infinity,
            child: CustomPaint(
              painter: _Code128Painter(widths: widths, barColor: barColor),
            ),
          ),
          if (showText) ...[
            const SizedBox(height: 6),
            Text(
              data,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.4,
                color: barColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Code128Painter extends CustomPainter {
  final List<int> widths;
  final Color barColor;

  const _Code128Painter({required this.widths, required this.barColor});

  @override
  void paint(Canvas canvas, Size size) {
    const int quietModules = 8;
    final int totalModules =
        widths.fold<int>(0, (sum, w) => sum + w) + (quietModules * 2);
    if (totalModules <= 0 || size.width <= 0) return;

    final double moduleWidth = size.width / totalModules;
    final paint = Paint()
      ..color = barColor
      ..style = PaintingStyle.fill;

    double x = quietModules * moduleWidth;
    for (int i = 0; i < widths.length; i++) {
      final double barW = widths[i] * moduleWidth;
      if (i.isEven) {
        canvas.drawRect(Rect.fromLTWH(x, 0, barW, size.height), paint);
      }
      x += barW;
    }
  }

  @override
  bool shouldRepaint(covariant _Code128Painter oldDelegate) =>
      oldDelegate.widths != widths || oldDelegate.barColor != barColor;
}

/// Interactive Specimen Barcode Sticker & Print Preview Dialog.
class SampleBarcodeLabelDialog extends StatelessWidget {
  final Map<String, dynamic> sample;
  final VoidCallback? onRegenerate;

  const SampleBarcodeLabelDialog({
    super.key,
    required this.sample,
    this.onRegenerate,
  });

  static Future<void> show(
    BuildContext context, {
    required Map<String, dynamic> sample,
    VoidCallback? onRegenerate,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => SampleBarcodeLabelDialog(
        sample: sample,
        onRegenerate: onRegenerate,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final barcode = (sample['sample_barcode'] ?? 'SMP-${sample['id']}').toString();
    final patientName = (sample['patient_name'] ?? 'Patient').toString();
    final patientDisplayId = (sample['patient_display_id'] ?? '--').toString();
    final age = sample['patient_age']?.toString() ?? '';
    final gender = sample['patient_gender']?.toString() ?? '';
    final ageGender = [
      if (age.isNotEmpty) '${age}Y',
      if (gender.isNotEmpty) gender,
    ].join(' / ');
    final testName = (sample['test_name'] ?? 'Lab Test').toString();
    final sampleType = (sample['sample_type'] ?? 'Serum').toString();
    final containerType = (sample['container_type'] ?? 'Standard Tube').toString();
    final source = (sample['order_source'] ?? 'OPD').toString();
    final priority = (sample['priority'] ?? 'Normal').toString();
    final ward = sample['ward_type']?.toString() ?? '';
    final bed = sample['bed_number']?.toString() ?? '';

    String createdStr = '--';
    if (sample['created_at'] != null) {
      final dt = DateTime.tryParse(sample['created_at'].toString());
      if (dt != null) {
        createdStr = DateFormat('dd MMM yyyy, hh:mm a').format(dt.toLocal());
      }
    }

    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 440,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.qr_code_2_rounded,
                    color: AppTheme.primaryColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Specimen Barcode Label',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                      Text(
                        'Code 128B printable specimen sticker',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Sticker Card Preview
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF0F172A), width: 1.4),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'SRI PONNI MEDICAL CENTRE • LAB',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: priority == 'Emergency' || priority == 'Urgent'
                              ? AppTheme.dangerBg
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: priority == 'Emergency' || priority == 'Urgent'
                                ? AppTheme.dangerColor.withValues(alpha: 0.4)
                                : const Color(0xFFCBD5E1),
                          ),
                        ),
                        child: Text(
                          '$priority • $source',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: priority == 'Emergency' || priority == 'Urgent'
                                ? AppTheme.dangerColor
                                : AppTheme.textPrimaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 14),
                  Text(
                    patientName,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      'ID: $patientDisplayId',
                      if (ageGender.isNotEmpty) ageGender,
                      if (source == 'IPD' && (ward.isNotEmpty || bed.isNotEmpty))
                        '$ward${bed.isNotEmpty ? ' (Bed $bed)' : ''}',
                    ].join(' • '),
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    testName,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Text(
                      '$sampleType • $containerType',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF334155),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Code128BarcodeWidget(data: barcode, height: 60),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.backgroundColor,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.borderColor.withValues(alpha: 0.7)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppTheme.borderColor),
                          ),
                          child: QrImageView(
                            data: '${(Uri.base.scheme == 'http' || Uri.base.scheme == 'https') ? Uri.base.origin : 'https://hms.sriponnimedicalcentre.com'}/scan/$barcode',
                            version: QrVersions.auto,
                            size: 68,
                            backgroundColor: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Scan with Google Lens / Phone',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.textPrimaryColor),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Point Google Lens at this QR code to open the specimen & lab result page directly.',
                                style: const TextStyle(fontSize: 11, color: AppTheme.textSecondaryColor),
                              ),
                              const SizedBox(height: 4),
                              TextButton.icon(
                                onPressed: () {
                                  final router = GoRouter.of(context);
                                  Navigator.of(context).pop();
                                  Future.delayed(const Duration(milliseconds: 150), () {
                                    router.go('/scan/$barcode');
                                  });
                                },
                                icon: const Icon(Icons.open_in_new_rounded, size: 14),
                                label: const Text('Open Scan Result Page', style: TextStyle(fontSize: 11.5)),
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: const Size(0, 26),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Req #${sample['id'] ?? '--'}',
                        style: const TextStyle(fontSize: 10, color: AppTheme.textSecondaryColor),
                      ),
                      Text(
                        'Ordered: $createdStr',
                        style: const TextStyle(fontSize: 10, color: AppTheme.textSecondaryColor),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: barcode));
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Copied barcode $barcode'),
                              backgroundColor: AppTheme.primaryColor,
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy_rounded, size: 15),
                        label: const Text('Copy'),
                      ),
                      if (onRegenerate != null)
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            onRegenerate!();
                          },
                          icon: const Icon(Icons.refresh_rounded, size: 15),
                          label: const Text('Regenerate'),
                        ),
                    ],
                  ),
                  ElevatedButton.icon(
                    onPressed: () => printSampleBarcodeLabel(context: context, sample: sample),
                    icon: const Icon(Icons.print_rounded, size: 16),
                    label: const Text('Print Label'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
