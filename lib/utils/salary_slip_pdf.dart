import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

String _pdfSafe(String value) {
  return value.replaceAll('₹', 'Rs. ').replaceAll('—', '-').replaceAll('−', '-');
}

String salarySlipFileName(String employeeName, String salaryMonth) {
  final cleanName = employeeName.trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');
  final cleanMonth = salaryMonth.trim().replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');
  final namePart = cleanName.isEmpty ? 'Employee' : cleanName;
  final monthPart = cleanMonth.isEmpty ? 'Salary_Slip' : cleanMonth;
  return 'Salary_Slip_${namePart}_$monthPart.pdf';
}

Future<Uint8List> buildSalarySlipPdfBytes({
  required String hospitalName,
  required String employeeName,
  required String employeeId,
  required String department,
  required String designation,
  required String salaryMonth,
  required String presentDays,
  required String paidLeave,
  required String unpaidLeave,
  required String approvedOtHours,
  required String monthlySalary,
  required String otAmount,
  required String employeePf,
  required String leaveDeduction,
  required String netSalary,
  required String paymentDate,
  required String paymentStatus,
  required String payrollStatus,
}) async {
  final doc = pw.Document();
  const primaryColor = PdfColor.fromInt(0xFF065D96);
  const borderColor = PdfColor.fromInt(0xFFCBD5E1);
  const mutedColor = PdfColor.fromInt(0xFF64748B);
  const lightBg = PdfColor.fromInt(0xFFF8FAFC);
  const netBg = PdfColor.fromInt(0xFFF0F9FF);
  const netBorder = PdfColor.fromInt(0xFFBAE6FD);

  pw.Widget kvRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(_pdfSafe(label), style: const pw.TextStyle(fontSize: 10, color: mutedColor)),
          pw.Text(_pdfSafe(value), style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
        ],
      ),
    );
  }

  pw.Widget sectionTitle(String title) {
    return pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(top: 12, bottom: 6),
      padding: const pw.EdgeInsets.only(bottom: 3),
      decoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: borderColor, width: 0.8)),
      ),
      child: pw.Text(
        title.toUpperCase(),
        style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: primaryColor),
      ),
    );
  }

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      build: (context) => pw.Container(
        padding: const pw.EdgeInsets.all(20),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: borderColor),
          borderRadius: pw.BorderRadius.circular(6),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Center(
              child: pw.Column(
                children: [
                  pw.Text(
                    _pdfSafe(hospitalName),
                    style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold, color: primaryColor),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    _pdfSafe('MONTHLY SALARY SLIP - $salaryMonth'),
                    style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.blueGrey800),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Divider(color: primaryColor, thickness: 1.5),
            sectionTitle('Employee Details'),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    children: [
                      kvRow('Employee Name', employeeName),
                      kvRow('Department', department),
                      kvRow('Salary Month', salaryMonth),
                    ],
                  ),
                ),
                pw.SizedBox(width: 24),
                pw.Expanded(
                  child: pw.Column(
                    children: [
                      kvRow('Employee ID', employeeId),
                      kvRow('Designation', designation),
                      kvRow('Payroll Status', payrollStatus),
                    ],
                  ),
                ),
              ],
            ),
            sectionTitle('Attendance Details'),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    children: [
                      kvRow('Present Days', presentDays),
                      kvRow('Unpaid Leave', unpaidLeave),
                    ],
                  ),
                ),
                pw.SizedBox(width: 24),
                pw.Expanded(
                  child: pw.Column(
                    children: [
                      kvRow('Paid Leave', paidLeave),
                      kvRow('Approved OT Hours', approvedOtHours),
                    ],
                  ),
                ),
              ],
            ),
            sectionTitle('Salary Details'),
            pw.Table(
              border: pw.TableBorder.all(color: borderColor, width: 0.7),
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: lightBg),
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Text('Earnings', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold))),
                    pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text('Amount', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)))),
                    pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Text('Deductions', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold))),
                    pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text('Amount', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)))),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Text('Fixed Monthly Salary', style: const pw.TextStyle(fontSize: 10))),
                    pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text(_pdfSafe(monthlySalary), style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)))),
                    pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Text('Employee PF', style: const pw.TextStyle(fontSize: 10))),
                    pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text(_pdfSafe(employeePf), style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)))),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Text('Approved OT Amount', style: const pw.TextStyle(fontSize: 10))),
                    pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text(_pdfSafe(otAmount), style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)))),
                    pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Text('Unpaid Leave Deduction', style: const pw.TextStyle(fontSize: 10))),
                    pw.Padding(padding: const pw.EdgeInsets.all(7), child: pw.Align(alignment: pw.Alignment.centerRight, child: pw.Text(_pdfSafe(leaveDeduction), style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)))),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 12),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: pw.BoxDecoration(
                color: netBg,
                border: pw.Border.all(color: netBorder),
                borderRadius: pw.BorderRadius.circular(5),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'Net Salary Payable (Monthly Salary + OT - PF - Unpaid Leave)',
                    style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.Text(
                    _pdfSafe(netSalary),
                    style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: primaryColor),
                  ),
                ],
              ),
            ),
            sectionTitle('Payment Details'),
            pw.Row(
              children: [
                pw.Expanded(child: kvRow('Payment Status', paymentStatus)),
                pw.SizedBox(width: 24),
                pw.Expanded(child: kvRow('Payment Date', paymentDate)),
              ],
            ),
            pw.Spacer(),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('System-generated salary slip', style: const pw.TextStyle(fontSize: 9, color: mutedColor)),
                pw.Text('Authorized Signatory', style: const pw.TextStyle(fontSize: 9, color: mutedColor)),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  return doc.save();
}
