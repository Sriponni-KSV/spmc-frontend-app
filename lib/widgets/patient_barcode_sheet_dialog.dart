import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../utils/app_theme.dart';
import 'sample_barcode_widget.dart';

/// Displays a Patient Barcode preview and prints 10 identical barcode labels
/// on a single printable label sheet. Never generates a new barcode on reprint.
class PatientBarcodeSheetDialog extends StatelessWidget {
  final String patientName;
  final String patientId;
  final String barcodeValue;
  final bool isNewRegistration;

  const PatientBarcodeSheetDialog({
    super.key,
    required this.patientName,
    required this.patientId,
    required this.barcodeValue,
    this.isNewRegistration = false,
  });

  static Future<void> show(
    BuildContext context, {
    required String patientName,
    required String patientId,
    required String barcodeValue,
    bool isNewRegistration = false,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => PatientBarcodeSheetDialog(
        patientName: patientName,
        patientId: patientId,
        barcodeValue: barcodeValue,
        isNewRegistration: isNewRegistration,
      ),
    );
  }

  Future<void> _printTenCopies(BuildContext context) async {
    final code =
        barcodeValue.trim().isNotEmpty ? barcodeValue.trim() : patientId.trim();
    try {
      await Printing.layoutPdf(
        name: 'Patient_Barcode_${patientId}_10_Copies.pdf',
        onLayout: (PdfPageFormat format) async {
          final doc = pw.Document();
          doc.addPage(
            pw.Page(
              pageFormat: PdfPageFormat.a4,
              margin: const pw.EdgeInsets.all(20),
              build: (pw.Context ctx) {
                final labels = List.generate(
                  10,
                  (_) => pw.Container(
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(
                        color: PdfColors.grey400,
                        width: 0.8,
                      ),
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Column(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      children: [
                        pw.Text(
                          'SRI PONNI MEDICAL CENTRE',
                          style: pw.TextStyle(
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.blue800,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          patientName,
                          maxLines: 1,
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.Text(
                          'Patient ID: $patientId',
                          style: const pw.TextStyle(
                            fontSize: 8.5,
                            color: PdfColors.grey700,
                          ),
                        ),
                        pw.SizedBox(height: 5),
                        pw.BarcodeWidget(
                          barcode: pw.Barcode.code128(),
                          data: code,
                          width: 170,
                          height: 40,
                          drawText: true,
                          textStyle: const pw.TextStyle(fontSize: 8),
                        ),
                      ],
                    ),
                  ),
                );
                return pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.Center(
                      child: pw.Text(
                        'Patient Barcode Sheet (10 Identical Copies) - $patientName ($patientId)',
                        style: const pw.TextStyle(
                          fontSize: 10,
                          color: PdfColors.grey700,
                        ),
                      ),
                    ),
                    pw.SizedBox(height: 10),
                    pw.Expanded(
                      child: pw.GridView(
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 10,
                        childAspectRatio: 2.0,
                        children: labels,
                      ),
                    ),
                  ],
                );
              },
            ),
          );
          return doc.save();
        },
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Print error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = barcodeValue.trim().isNotEmpty ? barcodeValue.trim() : patientId.trim();
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isNewRegistration
                              ? 'Patient Registered • 10 Barcode Labels Ready'
                              : 'Patient Barcode Label (10 Copies)',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          'Sri Ponni Medical Centre • $patientId',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, size: 18),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    const Text(
                      'SRI PONNI MEDICAL CENTRE',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      patientName,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      'Patient ID: $patientId',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Code128BarcodeWidget(
                      data: code,
                      height: 56,
                      showText: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Generates 10 identical labels on a single sheet encoding Patient ID ($code).',
                style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: () => _printTenCopies(context),
                    icon: const Icon(Icons.print_outlined, size: 18),
                    label: const Text('Print 10 Copies'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
