import 'dart:convert';
import 'dart:html' as html;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import '../widgets/discharge_summary_preview_dialog.dart';
import 'barcode_encoder.dart';

String? _cachedLogoDataUri;

Future<String> _getHospitalLogoDataUri() async {
  if (_cachedLogoDataUri != null) return _cachedLogoDataUri!;
  for (final path in const [
    'assets/image/full_logo.png',
    'assets/image/sriPonniLogo.png',
  ]) {
    try {
      final bytes = await rootBundle.load(path);
      final b64 = base64Encode(bytes.buffer.asUint8List());
      _cachedLogoDataUri = 'data:image/png;base64,$b64';
      return _cachedLogoDataUri!;
    } catch (_) {}
  }
  return '${html.window.location.origin}/assets/assets/image/sriPonniLogo.png';
}

Future<void> printHospitalReceipt({
  required BuildContext context,
  required Map<String, dynamic> invoice,
  required List<dynamic> items,
  required List<dynamic> payments,
}) async {
  try {
    final logoSrc = await _getHospitalLogoDataUri();
    final invNum = invoice['invoice_number'] ?? 'INV-RECEIPT';
    final patientName = invoice['patient_name'] ?? 'Patient';
    final patientDisplayId = invoice['patient_display_id'] ?? 'N/A';
    final phone = invoice['patient_phone'] ?? 'N/A';
    final gender = invoice['patient_gender'] ?? '';
    final age = invoice['patient_age'] != null
        ? '${invoice['patient_age']} Yrs'
        : '';
    final ageGender = [age, gender].where((s) => s.isNotEmpty).join(' / ');
    final docName = invoice['doctor_name'] ?? 'Consultant Doctor';
    final admType = invoice['admission_type'] ?? 'Outpatient';
    final bedNum = invoice['bed_number'];
    final wardType = invoice['ward_type'];
    final visitNum = invoice['home_visit_number'];
    final nurseName = invoice['nurse_name'];

    String locationInfo = admType;
    if (bedNum != null && bedNum.toString().isNotEmpty) {
      locationInfo = 'Bed: $bedNum (${wardType ?? 'General'})';
    } else if (visitNum != null && visitNum.toString().isNotEmpty) {
      locationInfo = 'Home Visit: $visitNum (Nurse: ${nurseName ?? 'Staff'})';
    }

    final otCaseDisplayId = invoice['ot_case_display_id'];
    final otSurgeryType = invoice['ot_surgery_type'];
    final otLeadSurgeon = invoice['ot_lead_surgeon'];
    final otAsstSurgeon = invoice['ot_assistant_surgeon'];
    final otAnaesthetist = invoice['ot_anaesthetist'];
    final otTheatreName = invoice['ot_theatre_name'];
    final hasOt = otCaseDisplayId != null || otSurgeryType != null;

    final rawDate = invoice['created_at'];
    final parsedDate = rawDate != null ? DateTime.tryParse(rawDate.toString()) : null;
    final dateStr = parsedDate != null
        ? DateFormat('dd-MM-yyyy hh:mm a').format(parsedDate.toLocal())
        : DateFormat('dd-MM-yyyy hh:mm a').format(DateTime.now());

    final totalAmount =
        double.tryParse((invoice['total_amount'] ?? 0).toString()) ?? 0.0;
    final discount =
        double.tryParse((invoice['discount'] ?? 0).toString()) ?? 0.0;
    final netAmount =
        double.tryParse((invoice['net_amount'] ?? 0).toString()) ?? 0.0;
    final paidAmount =
        double.tryParse((invoice['paid_amount'] ?? 0).toString()) ?? 0.0;
    final balanceDue = (netAmount - paidAmount).clamp(0.0, double.infinity);
    final paymentStatus = (invoice['payment_status'] ?? 'Unpaid')
        .toString()
        .toUpperCase();

    final statusColor = paymentStatus == 'PAID'
        ? '#15803d'
        : (paidAmount > 0 ? '#b45309' : '#dc2626');
    final statusBg = paymentStatus == 'PAID'
        ? '#dcfce7'
        : (paidAmount > 0 ? '#fef3c7' : '#fee2e2');

    // Build Items rows
    final StringBuffer itemsHtml = StringBuffer();
    for (int i = 0; i < items.length; i++) {
      final it = items[i];
      final qty = int.tryParse((it['quantity'] ?? 1).toString()) ?? 1;
      final price = double.tryParse((it['unit_price'] ?? 0).toString()) ?? 0.0;
      final sub = qty * price;
      final name = it['item_name'] ?? 'Service Charge';
      itemsHtml.write('''
        <tr>
          <td style="text-align: center; border-bottom: 1px solid #e2e8f0; padding: 8px 6px;">${i + 1}</td>
          <td style="border-bottom: 1px solid #e2e8f0; padding: 8px 6px; font-weight: 500;">$name</td>
          <td style="text-align: center; border-bottom: 1px solid #e2e8f0; padding: 8px 6px;">$qty</td>
          <td style="text-align: right; border-bottom: 1px solid #e2e8f0; padding: 8px 6px;">₹${price.toStringAsFixed(2)}</td>
          <td style="text-align: right; border-bottom: 1px solid #e2e8f0; padding: 8px 6px; font-weight: 600;">₹${sub.toStringAsFixed(2)}</td>
        </tr>
      ''');
    }

    if (items.isEmpty) {
      itemsHtml.write('''
        <tr>
          <td colspan="5" style="text-align: center; padding: 16px; color: #64748b; font-style: italic;">No itemized charges billed.</td>
        </tr>
      ''');
    }

    // Build Payments rows
    final StringBuffer paymentsHtml = StringBuffer();
    for (final p in payments) {
      final pDateRaw = p['payment_date'];
      final parsedPDate = pDateRaw != null ? DateTime.tryParse(pDateRaw.toString()) : null;
      final pDate = parsedPDate != null
          ? DateFormat('dd-MM-yyyy hh:mm a').format(parsedPDate.toLocal())
          : 'N/A';
      final pAmt = double.tryParse((p['amount'] ?? 0).toString()) ?? 0.0;
      final pMode = p['payment_mode'] ?? 'Cash';
      final pRef = p['transaction_reference'] ?? '-';
      paymentsHtml.write('''
        <tr>
          <td style="border-bottom: 1px solid #f1f5f9; padding: 6px 8px;">$pDate</td>
          <td style="border-bottom: 1px solid #f1f5f9; padding: 6px 8px; font-weight: 600;">$pMode</td>
          <td style="border-bottom: 1px solid #f1f5f9; padding: 6px 8px; color: #475569;">$pRef</td>
          <td style="text-align: right; border-bottom: 1px solid #f1f5f9; padding: 6px 8px; font-weight: 600; color: #15803d;">₹${pAmt.toStringAsFixed(2)}</td>
        </tr>
      ''');
    }

    final paymentsSection = payments.isNotEmpty
        ? '''
        <div style="margin-top: 16px;">
          <div style="font-size: 12px; font-weight: bold; color: #065D96; text-transform: uppercase; margin-bottom: 6px;">Payment Transactions:</div>
          <table style="width: 100%; border-collapse: collapse; font-size: 11.5px;">
            <thead>
              <tr style="background-color: #f8fafc; color: #475569;">
                <th style="text-align: left; padding: 6px 8px; border-bottom: 1px solid #cbd5e1;">Date & Time</th>
                <th style="text-align: left; padding: 6px 8px; border-bottom: 1px solid #cbd5e1;">Mode</th>
                <th style="text-align: left; padding: 6px 8px; border-bottom: 1px solid #cbd5e1;">Reference</th>
                <th style="text-align: right; padding: 6px 8px; border-bottom: 1px solid #cbd5e1;">Amount Paid</th>
              </tr>
            </thead>
            <tbody>
              $paymentsHtml
            </tbody>
          </table>
        </div>
        '''
        : '';

    final String otSection;
    if (hasOt) {
      final caseBadge = otCaseDisplayId != null
          ? '<span style="background-color: #dcfce7; padding: 1px 6px; border-radius: 4px; font-size: 10px; border: 1px solid #86efac;">$otCaseDisplayId</span>'
          : '';
      final surgItem = otSurgeryType != null
          ? '<div><span style="color: #64748b;">Surgery:</span> <b>$otSurgeryType</b></div>'
          : '';
      final thItem = otTheatreName != null
          ? '<div><span style="color: #64748b;">Theatre:</span> <b>$otTheatreName</b></div>'
          : '';
      final docItem = otLeadSurgeon != null
          ? '<div><span style="color: #64748b;">Lead Surgeon:</span> <b>$otLeadSurgeon</b></div>'
          : '';
      final asstItem = otAsstSurgeon != null
          ? '<div><span style="color: #64748b;">Assistant:</span> <b>$otAsstSurgeon</b></div>'
          : '';
      final anaeItem = otAnaesthetist != null
          ? '<div><span style="color: #64748b;">Anaesthetist:</span> <b>$otAnaesthetist</b></div>'
          : '';

      otSection =
          '''
        <div style="background-color: #f0fdf4; border: 1px solid #bbf7d0; border-radius: 6px; padding: 8px 12px; margin-bottom: 14px; font-size: 11px;">
          <div style="font-weight: bold; color: #166534; margin-bottom: 4px; display: flex; align-items: center; gap: 6px;">
            <span>OPERATION THEATRE & SURGICAL DETAILS</span>
            $caseBadge
          </div>
          <div style="display: flex; flex-wrap: wrap; gap: 14px; color: #374151;">
            $surgItem
            $thItem
            $docItem
            $asstItem
            $anaeItem
          </div>
        </div>
      ''';
    } else {
      otSection = '';
    }

    final htmlContent =
        '''
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="utf-8">
      <title>Receipt - $invNum</title>
      <style>
        @page {
          size: A4 portrait;
          margin: 0;
        }
        body {
          font-family: 'Segoe UI', Arial, sans-serif;
          color: #0f172a;
          margin: 0;
          padding: 20px;
          background-color: #fff;
          font-size: 12px;
          line-height: 1.4;
        }
        .receipt-card {
          max-width: 780px;
          margin: 0 auto;
          border: 1px solid #cbd5e1;
          border-radius: 8px;
          padding: 24px;
        }
        .header-table {
          width: 100%;
          border-bottom: 2px solid #065D96;
          padding-bottom: 14px;
          margin-bottom: 14px;
        }
        .hospital-title {
          font-size: 20px;
          font-weight: 800;
          color: #065D96;
          letter-spacing: 0.5px;
          margin: 0;
        }
        .hospital-subtitle {
          font-size: 12px;
          font-weight: 600;
          color: #475569;
          margin: 2px 0;
        }
        .hospital-meta {
          font-size: 11px;
          color: #64748b;
          margin: 2px 0;
        }
        .badge-bar {
          display: flex;
          justify-content: space-between;
          align-items: center;
          background-color: #f8fafc;
          border: 1px solid #e2e8f0;
          border-radius: 6px;
          padding: 8px 12px;
          margin-bottom: 14px;
        }
        .badge-title {
          font-size: 13px;
          font-weight: 800;
          color: #065D96;
          letter-spacing: 0.5px;
        }
        .badge-status {
          font-size: 11px;
          font-weight: 700;
          padding: 4px 10px;
          border-radius: 4px;
          background-color: $statusBg;
          color: $statusColor;
          border: 1px solid $statusColor;
        }
        .meta-grid {
          display: table;
          width: 100%;
          margin-bottom: 16px;
          border: 1px solid #e2e8f0;
          border-radius: 6px;
          background-color: #fdfdfd;
        }
        .meta-col {
          display: table-cell;
          width: 50%;
          padding: 10px 14px;
          vertical-align: top;
        }
        .meta-row {
          margin-bottom: 5px;
          font-size: 11.5px;
        }
        .meta-label {
          color: #64748b;
          font-weight: 500;
          display: inline-block;
          width: 110px;
        }
        .meta-value {
          font-weight: 700;
          color: #0f172a;
        }
        table.items-table {
          width: 100%;
          border-collapse: collapse;
          margin-top: 10px;
          margin-bottom: 16px;
          font-size: 12px;
        }
        table.items-table th {
          background-color: #f1f5f9;
          color: #065D96;
          font-weight: 700;
          border-top: 1px solid #cbd5e1;
          border-bottom: 1px solid #cbd5e1;
          padding: 8px 6px;
        }
        .summary-wrap {
          display: flex;
          justify-content: flex-end;
          margin-top: 12px;
        }
        .summary-box {
          width: 280px;
          border: 1px solid #e2e8f0;
          border-radius: 6px;
          background-color: #f8fafc;
          padding: 10px 14px;
        }
        .sum-row {
          display: flex;
          justify-content: space-between;
          padding: 3px 0;
          font-size: 12px;
        }
        .sum-total {
          border-top: 1px solid #cbd5e1;
          margin-top: 6px;
          padding-top: 6px;
          font-weight: 800;
          font-size: 13.5px;
          color: #065D96;
        }
        .footer-sec {
          margin-top: 24px;
          padding-top: 14px;
          border-top: 1px dashed #cbd5e1;
          display: flex;
          justify-content: space-between;
          align-items: flex-end;
        }
        .footer-note {
          font-size: 10.5px;
          color: #64748b;
          max-width: 440px;
        }
        .signature-box {
          text-align: center;
          width: 180px;
        }
        .sig-line {
          border-top: 1px solid #0f172a;
          margin-top: 40px;
          margin-bottom: 4px;
        }
        @media print {
          body {
            padding: 12mm;
            background: none;
          }
          .receipt-card {
            border: none;
            padding: 0;
          }
          .no-print {
            display: none !important;
          }
        }
      </style>
    </head>
    <body>
      <div class="receipt-card">
        <!-- Hospital Header with Logo -->
        <table class="header-table">
          <tr>
            <td style="width: 90px; vertical-align: middle;">
              <img src="$logoSrc" style="height: 60px; max-width: 85px; object-fit: contain;" alt="SPMC Logo" />
            </td>
            <td style="padding-left: 14px; vertical-align: middle;">
              <div class="hospital-title">SRI PONNI MEDICAL CENTRE</div>
              <div class="hospital-subtitle">Multi-Speciality Hospital & Research Institute</div>
              <div class="hospital-meta">124, Trichy Main Road, Namakkal, Tamil Nadu - 637001</div>
              <div class="hospital-meta">Ph: +91 4286 220000 / +91 98427 34567 | GSTIN: 33AAAAA0000A1Z5 | Reg: SPMC-TN-2024-0891</div>
            </td>
          </tr>
        </table>

        <!-- Receipt Title & Payment Status -->
        <div class="badge-bar">
          <div class="badge-title">OFFICIAL RECEIPT / TAX INVOICE</div>
          <div class="badge-status">$paymentStatus</div>
        </div>

        <!-- Demographics & Metadata Grid -->
        <div class="meta-grid">
          <div class="meta-col">
            <div class="meta-row"><span class="meta-label">Invoice / Bill No:</span> <span class="meta-value">$invNum</span></div>
            <div class="meta-row"><span class="meta-label">Date & Time:</span> <span class="meta-value">$dateStr</span></div>
            <div class="meta-row"><span class="meta-label">Visit / Category:</span> <span class="meta-value">$locationInfo</span></div>
            <div class="meta-row"><span class="meta-label">Doctor / Dept:</span> <span class="meta-value">$docName</span></div>
          </div>
          <div class="meta-col">
            <div class="meta-row"><span class="meta-label">Patient Name:</span> <span class="meta-value">$patientName</span></div>
            <div class="meta-row"><span class="meta-label">UHID / Patient ID:</span> <span class="meta-value">$patientDisplayId</span></div>
            <div class="meta-row"><span class="meta-label">Age / Gender:</span> <span class="meta-value">${ageGender.isEmpty ? 'N/A' : ageGender}</span></div>
            <div class="meta-row"><span class="meta-label">Phone:</span> <span class="meta-value">$phone</span></div>
          </div>
        </div>

        $otSection

        <!-- Itemized Charges Table -->
        <div style="font-size: 12px; font-weight: bold; color: #065D96; text-transform: uppercase; margin-bottom: 4px;">Itemized Billing Particulars:</div>
        <table class="items-table">
          <thead>
            <tr>
              <th style="width: 40px; text-align: center;">#</th>
              <th style="text-align: left;">Particulars / Service Description</th>
              <th style="width: 60px; text-align: center;">Qty</th>
              <th style="width: 100px; text-align: right;">Unit Rate (₹)</th>
              <th style="width: 110px; text-align: right;">Subtotal (₹)</th>
            </tr>
          </thead>
          <tbody>
            $itemsHtml
          </tbody>
        </table>

        <!-- Summary Totals -->
        <div class="summary-wrap">
          <div class="summary-box">
            <div class="sum-row">
              <span style="color: #475569;">Gross Bill Total:</span>
              <span style="font-weight: 600;">₹${totalAmount.toStringAsFixed(2)}</span>
            </div>
            ${discount > 0 ? '''
            <div class="sum-row" style="color: #dc2626;">
              <span>Discount Allowed:</span>
              <span>- ₹${discount.toStringAsFixed(2)}</span>
            </div>
            ''' : ''}
            ${() {
              final taxableAmt = double.tryParse((invoice['taxable_amount'] ?? '').toString()) ??
                  (totalAmount - discount).clamp(0.0, double.infinity);
              final gstRateVal = double.tryParse((invoice['gst_rate'] ?? 0).toString()) ?? 0.0;
              final rawGstAmt = double.tryParse((invoice['gst_amount'] ?? 0).toString()) ?? 0.0;
              final gstAmtVal = rawGstAmt > 0
                  ? rawGstAmt
                  : (gstRateVal > 0
                      ? double.parse((taxableAmt * (gstRateVal / 100.0)).toStringAsFixed(2))
                      : 0.0);
              final igstAmtVal = double.tryParse((invoice['igst_amount'] ?? 0).toString()) ?? 0.0;
              final bool isInterstate = invoice['is_interstate'] == true || igstAmtVal > 0;
              final String taxRows = (gstAmtVal > 0 || gstRateVal > 0)
                  ? (isInterstate
                      ? '<div class="sum-row"><span style="color:#475569;">IGST (${gstRateVal.toStringAsFixed(1)}%):</span><span>₹${(igstAmtVal > 0 ? igstAmtVal : gstAmtVal).toStringAsFixed(2)}</span></div>'
                      : '<div class="sum-row"><span style="color:#475569;">CGST (${(gstRateVal / 2).toStringAsFixed(1)}%):</span><span>₹${(gstAmtVal / 2).toStringAsFixed(2)}</span></div>'
                        '<div class="sum-row"><span style="color:#475569;">SGST (${(gstRateVal / 2).toStringAsFixed(1)}%):</span><span>₹${(gstAmtVal / 2).toStringAsFixed(2)}</span></div>') +
                    '<div class="sum-row" style="font-weight:600;"><span>Total GST (${gstRateVal.toStringAsFixed(1)}%):</span><span>₹${gstAmtVal.toStringAsFixed(2)}</span></div>'
                  : '<div class="sum-row" style="color:#64748b;"><span>GST (Tax Exempt 0%):</span><span>₹0.00</span></div>';
              return '<div class="sum-row"><span style="color:#475569;">Taxable Amount:</span><span>₹${taxableAmt.toStringAsFixed(2)}</span></div>$taxRows';
            }()}
            <div class="sum-row sum-total">
              <span>Net Payable Amount:</span>
              <span>₹${netAmount.toStringAsFixed(2)}</span>
            </div>
            <div class="sum-row" style="color: #15803d; font-weight: 600; margin-top: 4px;">
              <span>Amount Received:</span>
              <span>₹${paidAmount.toStringAsFixed(2)}</span>
            </div>
            <div class="sum-row" style="font-weight: 700; color: ${balanceDue > 0 ? '#dc2626' : '#15803d'};">
              <span>Balance Due:</span>
              <span>₹${balanceDue.toStringAsFixed(2)}</span>
            </div>
          </div>
        </div>

        <!-- Payments Ledger -->
        $paymentsSection

        <!-- Footer Notice & Signatory -->
        <div class="footer-sec">
          <div class="footer-note">
            <div>• This is an electronically generated official receipt and tax invoice.</div>
            <div>• All payments are subject to hospital realization. Keep this receipt for any future reference.</div>
            <div style="margin-top: 4px; font-weight: 600; color: #065D96;">24x7 Emergency Services & Ambulance: +91 4286 220000</div>
          </div>
          <div class="signature-box">
            <div class="sig-line"></div>
            <div style="font-size: 11px; font-weight: bold; color: #334155;">Authorized Cashier</div>
            <div style="font-size: 10px; color: #64748b;">Sri Ponni Medical Centre</div>
          </div>
        </div>
      </div>
    </body>
    </html>
    ''';

    _openHtmlPrintWindow(context, htmlContent);
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Print error: $e'),
        backgroundColor: const Color(0xFFE53E3E),
      ),
    );
  }
}

void _printHtmlInHiddenFrame(BuildContext context, String htmlContent) {
  final existingIframe = html.document.getElementById('__spmc_print_frame__');
  if (existingIframe != null) {
    existingIframe.remove();
  }

  final printableHtml = htmlContent.contains('</body>')
      ? htmlContent.replaceFirst(
          '</body>',
          '<script>'
          'function __triggerSpmcPrint() { try { window.focus(); window.print(); } catch (e) {} }'
          'window.addEventListener("load", function() {'
          '  var imgs = Array.prototype.slice.call(document.images || []);'
          '  var pending = imgs.filter(function(i) { return !i.complete; });'
          '  if (pending.length === 0) { setTimeout(__triggerSpmcPrint, 120); return; }'
          '  var done = 0;'
          '  function onDone() { done++; if (done >= pending.length) setTimeout(__triggerSpmcPrint, 120); }'
          '  pending.forEach(function(i) { i.addEventListener("load", onDone); i.addEventListener("error", onDone); });'
          '  setTimeout(__triggerSpmcPrint, 1200);'
          '});'
          '</script></body>',
        )
      : htmlContent;

  final iframe = html.IFrameElement()
    ..id = '__spmc_print_frame__'
    ..style.position = 'fixed'
    ..style.left = '-9999px'
    ..style.top = '0'
    ..style.width = '800px'
    ..style.height = '1000px'
    ..style.border = '0'
    ..srcdoc = printableHtml;

  html.document.body?.append(iframe);
}

/// In-page print preview entrypoint: opens the high-fidelity printable page preview dialog
/// directly on the same page, allowing reviewing before printing without opening extra tabs.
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

/// Triggers clean iframe-based printing of the Discharge Summary HTML document
/// directly to the browser / OS print dialog without opening any new tab.
void triggerDischargeSummaryHtmlPrint({
  required BuildContext context,
  required Map<String, dynamic> admission,
  required String finalDiagnosis,
  required String treatmentSummary,
  required String medicationPlan,
  String? dischargeInstructions,
  String? followUpDate,
}) {
  try {
    final patientName = (admission['patient_name'] ?? 'Patient').toString();
    final patientDisplayId =
        (admission['patient_display_id'] ?? admission['patient_id'] ?? '--')
            .toString();
    final age = admission['patient_age'] != null
        ? '${admission['patient_age']} Yrs'
        : '--';
    final gender = (admission['patient_gender'] ?? '--').toString();
    final doctor = (admission['doctor_name'] ?? 'Attending Consultant')
        .toString();
    final bedNum = (admission['bed_number'] ?? '--').toString();
    final ward = (admission['ward_type'] ?? 'General Ward').toString();

    String admDate = '--';
    if (admission['admission_date'] != null) {
      final parsed = DateTime.tryParse(admission['admission_date'].toString());
      if (parsed != null) {
        admDate = DateFormat('dd/MM/yyyy hh:mm a').format(parsed.toLocal());
      } else {
        admDate = admission['admission_date'].toString();
      }
    }
    final dischDate = DateFormat('dd/MM/yyyy hh:mm a').format(DateTime.now());

    final cleanDiagnosis = finalDiagnosis.trim().isNotEmpty
        ? finalDiagnosis.trim()
        : 'Under Investigation / Clinical Review';
    final cleanTreatment = treatmentSummary.trim().isNotEmpty
        ? treatmentSummary.trim()
        : 'Patient received in-hospital supportive and medical management as per clinical protocol.';
    final cleanMeds = medicationPlan.trim().isNotEmpty
        ? medicationPlan.trim()
        : 'Continue current prescribed oral medications.';
    final cleanInstructions =
        (dischargeInstructions != null &&
            dischargeInstructions.trim().isNotEmpty)
        ? dischargeInstructions.trim()
        : 'Take adequate rest and maintain hydration. Avoid heavy physical activity for 7 days. Return to emergency if fever or severe pain develops.';
    final cleanFollowUp =
        (followUpDate != null && followUpDate.trim().isNotEmpty)
        ? followUpDate.trim()
        : 'Review after 5-7 days or SOS.';

    final htmlContent =
        '''
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="utf-8">
      <title>Discharge Summary - $patientName</title>
      <style>
        @page { size: A4 portrait; margin: 15mm; }
        body { font-family: 'Segoe UI', Arial, sans-serif; color: #0f172a; margin: 0; padding: 20px; font-size: 13px; line-height: 1.5; background: #fff; }
        .doc-card { max-width: 800px; margin: 0 auto; border: 1px solid #cbd5e1; padding: 28px; border-radius: 8px; }
        .header-table { width: 100%; border-bottom: 2px solid #065D96; padding-bottom: 12px; margin-bottom: 16px; }
        .h-title { font-size: 20px; font-weight: 800; color: #065D96; letter-spacing: 0.5px; }
        .h-sub { font-size: 11px; color: #475569; font-weight: 500; }
        .h-badge { font-size: 12px; font-weight: 700; color: #166534; background: #dcfce7; padding: 4px 10px; border-radius: 4px; display: inline-block; margin-top: 4px; }
        .demo-box { background: #f8fafc; border: 1px solid #e2e8f0; border-radius: 6px; padding: 12px; margin-bottom: 18px; }
        .demo-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px 16px; font-size: 12px; }
        .demo-label { color: #64748b; font-weight: 600; }
        .demo-val { font-weight: 700; color: #0f172a; }
        .section-title { font-size: 13px; font-weight: 800; color: #065D96; text-transform: uppercase; margin-top: 16px; margin-bottom: 6px; border-bottom: 1px solid #e2e8f0; padding-bottom: 4px; }
        .content-box { background: #ffffff; padding: 8px 0; white-space: pre-line; color: #1e293b; font-size: 12.5px; }
        .med-box { background: #f0fdf4; border: 1px solid #bbf7d0; border-radius: 6px; padding: 10px 14px; white-space: pre-line; color: #14532d; font-weight: 500; font-size: 12px; }
        .footer-sec { margin-top: 36px; padding-top: 16px; border-top: 1px dashed #cbd5e1; display: flex; justify-content: space-between; align-items: flex-end; }
        .sig-box { text-align: center; width: 200px; }
        .sig-line { border-top: 1px solid #0f172a; margin-top: 44px; margin-bottom: 4px; }
        @media print {
          body { padding: 0; }
          .doc-card { border: none; padding: 0; }
        }
      </style>
    </head>
    <body>
      <div class="doc-card">
        <table class="header-table">
          <tr>
            <td style="width: 80px; vertical-align: middle;">
              <img src="/assets/assets/image/full_logo.png" onerror="this.src='assets/image/full_logo.png';" style="height: 55px; max-width: 75px; object-fit: contain;" alt="SPMC Logo" />
            </td>
            <td style="padding-left: 12px; vertical-align: middle;">
              <div class="h-title">SRI PONNI MEDICAL CENTER</div>
              <div class="h-sub">Inpatient Department • Comprehensive Discharge Summary</div>
              <div class="h-sub">Govt Reg No: SPMC-TN-2026 • 24x7 Helpline: +91 44 2833 4455</div>
            </td>
            <td style="text-align: right; vertical-align: middle;">
              <span class="h-badge">DISCHARGE SUMMARY</span>
            </td>
          </tr>
        </table>

        <div class="demo-box">
          <div class="demo-grid">
            <div><span class="demo-label">Patient Name:</span> <span class="demo-val">$patientName</span></div>
            <div><span class="demo-label">UHID / Patient ID:</span> <span class="demo-val">$patientDisplayId</span></div>
            <div><span class="demo-label">Age / Gender:</span> <span class="demo-val">$age / $gender</span></div>
            <div><span class="demo-label">Admission Date:</span> <span class="demo-val">$admDate</span></div>
            <div><span class="demo-label">Discharge Date:</span> <span class="demo-val">$dischDate</span></div>
            <div><span class="demo-label">Consultant Doctor:</span> <span class="demo-val">Dr. $doctor</span></div>
            <div><span class="demo-label">Ward / Bed:</span> <span class="demo-val">$ward Ward (Bed $bedNum)</span></div>
          </div>
        </div>

        <div class="section-title">1. Final Diagnosis</div>
        <div class="content-box" style="font-weight: 700; color: #b91c1c;">$cleanDiagnosis</div>

        <div class="section-title">2. Hospital Course and Treatment Summary</div>
        <div class="content-box">$cleanTreatment</div>

        <div class="section-title">3. Discharge Medication Plan</div>
        <div class="med-box">$cleanMeds</div>

        <div class="section-title">4. Discharge Instructions and Warning Signs</div>
        <div class="content-box">$cleanInstructions</div>

        <div class="section-title">5. Follow-Up Plan and Review</div>
        <div class="content-box" style="font-weight: 600;">$cleanFollowUp</div>

        <div class="footer-sec">
          <div style="font-size: 11px; color: #64748b; max-width: 440px;">
            <div>• This document serves as the official inpatient discharge summary.</div>
            <div>• In case of acute medical emergencies, report immediately to our 24x7 Casualty.</div>
          </div>
          <div class="sig-box">
            <div class="sig-line"></div>
            <div style="font-size: 12px; font-weight: bold; color: #0f172a;">Dr. $doctor</div>
            <div style="font-size: 10px; color: #64748b;">Consultant Physician / Surgeon</div>
          </div>
        </div>
      </div>
    </body>
    </html>
    ''';

    _openHtmlPrintWindow(context, htmlContent);
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Print error: $e'),
        backgroundColor: const Color(0xFFE53E3E),
      ),
    );
  }
}

void _openHtmlPrintWindow(BuildContext context, String htmlContent) {
  html.document.getElementById('__spmc_print_root__')?.remove();
  html.document.getElementById('__spmc_print_style__')?.remove();

  final bodyMatch = RegExp(r'<body[^>]*>([\s\S]*?)</body>', caseSensitive: false).firstMatch(htmlContent);
  final styleMatches = RegExp(r'<style[^>]*>([\s\S]*?)</style>', caseSensitive: false).allMatches(htmlContent);
  final extractedStyles = styleMatches.map((m) => m.group(1) ?? '').join('\n');
  final bodyInner = (bodyMatch?.group(1) ?? htmlContent)
      .replaceAll(RegExp(r'<script[\s\S]*?</script>', caseSensitive: false), '');

  final styleEl = html.StyleElement()
    ..id = '__spmc_print_style__'
    ..text = '''
      @media screen { #__spmc_print_root__ { display: none !important; } }
      @media print {
        html, body {
          margin: 0 !important;
          padding: 0 !important;
          background: #ffffff !important;
          height: auto !important;
          overflow: visible !important;
        }
        body > *:not(#__spmc_print_root__) { display: none !important; }
        #__spmc_print_root__ {
          display: block !important;
          width: 100% !important;
          position: static !important;
        }
      }
      $extractedStyles
    ''';

  final rootEl = html.DivElement()
    ..id = '__spmc_print_root__'
    ..setInnerHtml(bodyInner, treeSanitizer: html.NodeTreeSanitizer.trusted);

  html.document.head?.append(styleEl);
  html.document.body?.append(rootEl);

  late final html.EventListener cleanupListener;
  cleanupListener = (_) {
    rootEl.remove();
    styleEl.remove();
    html.window.removeEventListener('afterprint', cleanupListener);
  };
  html.window.addEventListener('afterprint', cleanupListener);

  Future.delayed(const Duration(milliseconds: 100), () {
    html.window.print();
  });
}

void printSampleBarcodeLabel({
  required BuildContext context,
  required Map<String, dynamic> sample,
}) {
  try {
    const esc = HtmlEscape();
    final barcode = (sample['sample_barcode'] ?? 'SMP-${sample['id']}').toString().trim();
    final patientName = esc.convert((sample['patient_name'] ?? 'Patient').toString());
    final patientDisplayId = esc.convert((sample['patient_display_id'] ?? '--').toString());
    final age = sample['patient_age']?.toString() ?? '';
    final gender = sample['patient_gender']?.toString() ?? '';
    final ageGender = esc.convert([if (age.isNotEmpty) '${age}Y', gender].where((s) => s.isNotEmpty).join(' / '));
    final testName = esc.convert((sample['test_name'] ?? 'Lab Test').toString());
    final sampleType = esc.convert((sample['sample_type'] ?? 'Serum').toString());
    final containerType = esc.convert((sample['container_type'] ?? 'Standard Tube').toString());
    final source = esc.convert((sample['order_source'] ?? 'OPD').toString());
    final ward = sample['ward_type']?.toString() ?? '';
    final bed = sample['bed_number']?.toString() ?? '';
    final locationSuffix = source == 'IPD' && (ward.isNotEmpty || bed.isNotEmpty)
        ? ' • ${esc.convert(ward)} ${bed.isNotEmpty ? 'Bed ${esc.convert(bed)}' : ''}'.trim()
        : '';
    final priority = esc.convert((sample['priority'] ?? 'Normal').toString());
    final printedAt = DateFormat('dd MMM yyyy, hh:mm a').format(DateTime.now());
    final barcodeSvg = Code128Encoder.toSvg(barcode, width: 260, height: 54);

    final htmlContent = '''
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="utf-8" />
      <title>Lab Sample Label - ${esc.convert(barcode)}</title>
      <style>
        @page { size: auto; margin: 10mm; }
        body {
          font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
          margin: 0;
          padding: 16px;
          background: #ffffff;
          color: #0f172a;
        }
        .sticker {
          width: 310px;
          border: 1.5px solid #0f172a;
          border-radius: 8px;
          padding: 12px 14px;
          box-sizing: border-box;
        }
        .hdr {
          display: flex;
          justify-content: space-between;
          align-items: center;
          border-bottom: 1px solid #cbd5e1;
          padding-bottom: 6px;
          margin-bottom: 8px;
        }
        .hosp {
          font-size: 10px;
          font-weight: 800;
          letter-spacing: 0.4px;
          color: #0b4f6c;
        }
        .prio {
          font-size: 9.5px;
          font-weight: 700;
          padding: 2px 6px;
          border-radius: 4px;
          border: 1px solid #94a3b8;
        }
        .pt-name {
          font-size: 13px;
          font-weight: 800;
          margin-bottom: 2px;
        }
        .pt-meta {
          font-size: 10.5px;
          color: #475569;
          margin-bottom: 6px;
        }
        .test-name {
          font-size: 12px;
          font-weight: 700;
          color: #0f172a;
          margin-bottom: 4px;
        }
        .spec-meta {
          font-size: 10px;
          color: #334155;
          background: #f8fafc;
          border: 1px solid #e2e8f0;
          border-radius: 4px;
          padding: 4px 6px;
          margin-bottom: 8px;
        }
        .barcode-wrap {
          text-align: center;
          padding-top: 2px;
        }
        .barcode-text {
          font-family: "Courier New", monospace;
          font-size: 11.5px;
          font-weight: 700;
          letter-spacing: 1.2px;
          margin-top: 2px;
        }
        .footer {
          font-size: 9px;
          color: #64748b;
          margin-top: 6px;
          display: flex;
          justify-content: space-between;
        }
      </style>
    </head>
    <body>
      <div class="sticker">
        <div class="hdr">
          <div class="hosp">SRI PONNI MEDICAL CENTRE • LAB</div>
          <div class="prio">$priority • $source</div>
        </div>
        <div class="pt-name">$patientName</div>
        <div class="pt-meta">ID: $patientDisplayId${ageGender.isNotEmpty ? ' • $ageGender' : ''}$locationSuffix</div>
        <div class="test-name">$testName</div>
        <div class="spec-meta">$sampleType • $containerType</div>
        <div class="barcode-wrap">
          $barcodeSvg
          <div class="barcode-text">${esc.convert(barcode)}</div>
        </div>
        <div class="footer">
          <span>Req #${sample['id'] ?? ''}</span>
          <span>Printed: $printedAt</span>
        </div>
      </div>
    </body>
    </html>
    ''';

    _printHtmlInHiddenFrame(context, htmlContent);
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Print error: $e'),
        backgroundColor: const Color(0xFFE53E3E),
      ),
    );
  }
}
