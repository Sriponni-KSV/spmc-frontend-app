import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../widgets/discharge_summary_preview_dialog.dart';

void _showPdfPrintPreviewDialog(
  BuildContext context, {
  required String title,
  required String fileName,
  required Future<Uint8List> Function(PdfPageFormat format) buildPdf,
  PdfPageFormat initialPageFormat = PdfPageFormat.a4,
}) {
  showDialog<void>(
    context: context,
    builder: (ctx) {
      final media = MediaQuery.of(ctx);
      return Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
        child: SizedBox(
          width: media.size.width * 0.95,
          height: media.size.height * 0.82,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                color: const Color(0xFFF8FAFC),
                child: Row(
                  children: [
                    const Icon(Icons.print_outlined, color: Color(0xFF0F5A8E), size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F5A8E),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      icon: const Icon(Icons.close, size: 22),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: PdfPreview(
                  build: buildPdf,
                  initialPageFormat: initialPageFormat,
                  canChangePageFormat: false,
                  canChangeOrientation: false,
                  canDebug: false,
                  allowPrinting: true,
                  allowSharing: true,
                  pdfFileName: fileName,
                  loadingWidget: const Center(child: CircularProgressIndicator()),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

void printHospitalReceipt({
  required BuildContext context,
  required Map<String, dynamic> invoice,
  required List<dynamic> items,
  required List<dynamic> payments,
}) {
  final invNo = (invoice['invoice_number'] ?? 'INV-${invoice['id'] ?? ''}').toString();
  final patientName = (invoice['patient_name'] ?? 'Patient').toString();
  final patientId = (invoice['patient_display_id'] ?? invoice['patient_id'] ?? '--').toString();
  final status = (invoice['payment_status'] ?? 'Pending').toString();
  final total = double.tryParse('${invoice['total_amount'] ?? invoice['net_amount'] ?? 0}') ?? 0;
  final net = double.tryParse('${invoice['net_amount'] ?? total}') ?? total;
  final paid = double.tryParse('${invoice['paid_amount'] ?? 0}') ?? 0;
  final due = (net - paid).clamp(0, double.infinity);

  String dateStr = DateFormat('dd-MM-yyyy hh:mm a').format(DateTime.now());
  if (invoice['created_at'] != null) {
    final dt = DateTime.tryParse(invoice['created_at'].toString());
    if (dt != null) dateStr = DateFormat('dd-MM-yyyy hh:mm a').format(dt.toLocal());
  }

  _showPdfPrintPreviewDialog(
    context,
    title: 'Receipt Preview — $invNo',
    fileName: 'Receipt_$invNo.pdf',
    buildPdf: (format) async {
      final doc = pw.Document();
      doc.addPage(
        pw.Page(
          pageFormat: format,
          margin: const pw.EdgeInsets.all(24),
          build: (_) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'SRI PONNI MEDICAL CENTRE',
                style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#0F5A8E')),
              ),
              pw.Text('Multi-Speciality Hospital & Research Institute', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
              pw.SizedBox(height: 10),
              pw.Divider(color: PdfColor.fromHex('#0F5A8E'), thickness: 1.5),
              pw.SizedBox(height: 8),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('OFFICIAL RECEIPT / TAX INVOICE', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.grey600),
                      borderRadius: pw.BorderRadius.circular(4),
                    ),
                    child: pw.Text(status.toUpperCase(), style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                  ),
                ],
              ),
              pw.SizedBox(height: 12),
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey300),
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text('Invoice No: $invNo', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                        pw.Text('Date: $dateStr', style: const pw.TextStyle(fontSize: 10)),
                      ],
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text('Patient: $patientName ($patientId)', style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
              ),
              pw.SizedBox(height: 14),
              pw.TableHelper.fromTextArray(
                headerStyle: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#0F5A8E')),
                cellStyle: const pw.TextStyle(fontSize: 9.5),
                headers: const ['#', 'Description', 'Qty', 'Rate', 'Amount'],
                data: List<List<String>>.generate(items.length, (i) {
                  final it = items[i] as Map? ?? {};
                  final desc = (it['item_name'] ?? it['description'] ?? 'Service').toString();
                  final qty = (it['quantity'] ?? 1).toString();
                  final rate = (it['unit_price'] ?? it['amount'] ?? 0).toString();
                  final amt = (it['total_price'] ?? it['amount'] ?? 0).toString();
                  return ['${i + 1}', desc, qty, 'Rs. $rate', 'Rs. $amt'];
                }),
              ),
              pw.SizedBox(height: 14),
              pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Taxable Amount: Rs. ${(double.tryParse((invoice['taxable_amount'] ?? '').toString()) ?? net).toStringAsFixed(2)}',
                      style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700),
                    ),
                    if ((double.tryParse((invoice['gst_amount'] ?? 0).toString()) ?? 0.0) > 0 ||
                        (double.tryParse((invoice['gst_rate'] ?? 0).toString()) ?? 0.0) > 0) ...[
                      if (invoice['is_interstate'] == true ||
                          (double.tryParse((invoice['igst_amount'] ?? 0).toString()) ?? 0.0) > 0)
                        pw.Text(
                          'IGST (${(double.tryParse((invoice['gst_rate'] ?? 0).toString()) ?? 0.0).toStringAsFixed(1)}%): Rs. ${(double.tryParse((invoice['igst_amount'] ?? invoice['gst_amount'] ?? 0).toString()) ?? 0.0).toStringAsFixed(2)}',
                          style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700),
                        )
                      else ...[
                        pw.Text(
                          'CGST (${((double.tryParse((invoice['gst_rate'] ?? 0).toString()) ?? 0.0) / 2).toStringAsFixed(1)}%): Rs. ${((double.tryParse((invoice['gst_amount'] ?? 0).toString()) ?? 0.0) / 2).toStringAsFixed(2)}',
                          style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700),
                        ),
                        pw.Text(
                          'SGST (${((double.tryParse((invoice['gst_rate'] ?? 0).toString()) ?? 0.0) / 2).toStringAsFixed(1)}%): Rs. ${((double.tryParse((invoice['gst_amount'] ?? 0).toString()) ?? 0.0) / 2).toStringAsFixed(2)}',
                          style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700),
                        ),
                      ],
                    ] else
                      pw.Text(
                        'GST (Tax Exempt 0%): Rs. 0.00',
                        style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700),
                      ),
                    pw.Text('Net Payable: Rs. ${net.toStringAsFixed(2)}', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Amount Paid: Rs. ${paid.toStringAsFixed(2)}', style: const pw.TextStyle(fontSize: 10, color: PdfColors.green800)),
                    pw.Text('Balance Due: Rs. ${due.toStringAsFixed(2)}', style: const pw.TextStyle(fontSize: 10, color: PdfColors.red800)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
      return doc.save();
    },
  );
}

void printDischargeSummary({
  required BuildContext context,
  required Map<String, dynamic> admission,
  required String finalDiagnosis,
  required String treatmentSummary,
  required String medicationPlan,
  String? dischargeInstructions,
  String? followUpDate,
}) {
  DischargeSummaryPreviewDialog.show(
    context,
    admission: admission,
    finalDiagnosis: finalDiagnosis,
    treatmentSummary: treatmentSummary,
    medicationPlan: medicationPlan,
    dischargeInstructions: dischargeInstructions,
    followUpDate: followUpDate,
  );
}

void triggerDischargeSummaryHtmlPrint({
  required BuildContext context,
  required Map<String, dynamic> admission,
  required String finalDiagnosis,
  required String treatmentSummary,
  required String medicationPlan,
  String? dischargeInstructions,
  String? followUpDate,
}) {
  final patientName = (admission['patient_name'] ?? 'Patient').toString();
  final patientId = (admission['patient_display_id'] ?? admission['patient_id'] ?? '--').toString();

  _showPdfPrintPreviewDialog(
    context,
    title: 'Discharge Summary — $patientName',
    fileName: 'Discharge_Summary_$patientId.pdf',
    buildPdf: (format) async {
      final doc = pw.Document();
      doc.addPage(
        pw.MultiPage(
          pageFormat: format,
          margin: const pw.EdgeInsets.all(24),
          build: (_) => [
            pw.Text(
              'SRI PONNI MEDICAL CENTRE — DISCHARGE SUMMARY',
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#0F5A8E')),
            ),
            pw.SizedBox(height: 6),
            pw.Text('Patient: $patientName ($patientId) • Ward: ${admission['ward_type'] ?? '--'} (${admission['bed_number'] ?? '--'})', style: const pw.TextStyle(fontSize: 10)),
            pw.Divider(),
            pw.SizedBox(height: 8),
            pw.Text('Final Diagnosis', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
            pw.Text(finalDiagnosis.isEmpty ? '--' : finalDiagnosis, style: const pw.TextStyle(fontSize: 10)),
            pw.SizedBox(height: 10),
            pw.Text('Treatment Summary', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
            pw.Text(treatmentSummary.isEmpty ? '--' : treatmentSummary, style: const pw.TextStyle(fontSize: 10)),
            pw.SizedBox(height: 10),
            pw.Text('Medication Plan', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
            pw.Text(medicationPlan.isEmpty ? '--' : medicationPlan, style: const pw.TextStyle(fontSize: 10)),
            if ((dischargeInstructions ?? '').trim().isNotEmpty) ...[
              pw.SizedBox(height: 10),
              pw.Text('Discharge Instructions', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
              pw.Text(dischargeInstructions!.trim(), style: const pw.TextStyle(fontSize: 10)),
            ],
            if ((followUpDate ?? '').trim().isNotEmpty) ...[
              pw.SizedBox(height: 10),
              pw.Text('Follow-Up Date: ${followUpDate!.trim()}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
            ],
          ],
        ),
      );
      return doc.save();
    },
  );
}

void printSampleBarcodeLabel({
  required BuildContext context,
  required Map<String, dynamic> sample,
}) {
  final barcode = (sample['sample_barcode'] ?? 'SMP-${sample['id']}').toString();
  final patientName = (sample['patient_name'] ?? 'Patient').toString();
  final patientId = (sample['patient_display_id'] ?? '--').toString();
  final testName = (sample['test_name'] ?? 'Lab Test').toString();
  final sampleType = (sample['sample_type'] ?? 'Serum').toString();
  final container = (sample['container_type'] ?? 'Standard Tube').toString();
  final source = (sample['order_source'] ?? 'OPD').toString();
  final age = sample['patient_age']?.toString() ?? '';
  final gender = sample['patient_gender']?.toString() ?? '';
  final ageGender = [
    if (age.isNotEmpty) '${age}Y',
    if (gender.isNotEmpty) gender,
  ].join(' / ');

  _showPdfPrintPreviewDialog(
    context,
    title: 'Barcode Label — $barcode',
    fileName: 'Barcode_$barcode.pdf',
    initialPageFormat: PdfPageFormat(90 * PdfPageFormat.mm, 55 * PdfPageFormat.mm, marginAll: 4 * PdfPageFormat.mm),
    buildPdf: (format) async {
      final doc = pw.Document();
      doc.addPage(
        pw.Page(
          pageFormat: format,
          build: (_) => pw.Container(
            padding: const pw.EdgeInsets.all(6),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey600, width: 0.8),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'SRI PONNI MEDICAL CENTRE',
                      style: pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold, color: PdfColor.fromHex('#0F5A8E')),
                    ),
                    pw.Text(source, style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
                pw.Text(
                  '$patientName ($patientId)${ageGender.isNotEmpty ? ' • $ageGender' : ''}',
                  style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
                  maxLines: 1,
                ),
                pw.Text(
                  '$testName • $sampleType ($container)',
                  style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.grey800),
                  maxLines: 1,
                ),
                pw.SizedBox(height: 3),
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        children: [
                          pw.BarcodeWidget(
                            barcode: pw.Barcode.code128(),
                            data: barcode,
                            height: 28,
                            drawText: false,
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(barcode, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold)),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 6),
                    pw.BarcodeWidget(
                      barcode: pw.Barcode.qrCode(),
                      data: 'https://hms.sriponnimedicalcentre.com/scan/$barcode',
                      width: 34,
                      height: 34,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      return doc.save();
    },
  );
}
