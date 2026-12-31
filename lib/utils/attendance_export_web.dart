// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'salary_slip_pdf.dart';

String _csvEscape(String value) {
  final escaped = value.replaceAll('"', '""');
  if (escaped.contains(',') || escaped.contains('"') || escaped.contains('\n')) {
    return '"$escaped"';
  }
  return escaped;
}

String _htmlEscape(String value) {
  return value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');
}

void exportAttendanceCsv({
  required BuildContext context,
  required String filename,
  required List<String> headers,
  required List<List<String>> rows,
}) {
  final buffer = StringBuffer('\uFEFF');
  buffer.writeln(headers.map(_csvEscape).join(','));
  for (final row in rows) {
    buffer.writeln(row.map(_csvEscape).join(','));
  }

  final bytes = utf8.encode(buffer.toString());
  final blob = html.Blob([bytes], 'text/csv;charset=utf-8;');
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..setAttribute('download', '$filename.csv')
    ..style.display = 'none';
  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  html.Url.revokeObjectUrl(url);

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('Exported $filename.csv successfully.'),
      backgroundColor: const Color(0xFF16A34A),
    ),
  );
}

void printAttendancePdf({
  required BuildContext context,
  required String title,
  required String subtitle,
  required List<String> headers,
  required List<List<String>> rows,
}) {
  final thHtml = headers.map((h) => '<th>${_htmlEscape(h)}</th>').join();
  final trHtml = rows
      .map((r) => '<tr>${r.map((c) => '<td>${_htmlEscape(c)}</td>').join()}</tr>')
      .join();

  final htmlContent = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8" />
  <title>${_htmlEscape(title)}</title>
  <style>
    body { font-family: Arial, sans-serif; padding: 24px; color: #1e293b; }
    .header { border-bottom: 2px solid #065D96; padding-bottom: 12px; margin-bottom: 16px; }
    .hospital { font-size: 20px; font-weight: bold; color: #065D96; }
    .title { font-size: 16px; font-weight: bold; margin-top: 6px; }
    .subtitle { font-size: 12px; color: #64748b; margin-top: 2px; }
    table { width: 100%; border-collapse: collapse; margin-top: 12px; font-size: 12px; }
    th { background: #f1f5f9; color: #0f172a; text-align: left; padding: 8px; border: 1px solid #cbd5e1; }
    td { padding: 8px; border: 1px solid #e2e8f0; }
    tr:nth-child(even) td { background: #f8fafc; }
    @media print { body { padding: 0; } }
  </style>
</head>
<body>
  <div class="header">
    <div class="hospital">Sri Ponni Medical Centre — Staff Attendance Report</div>
    <div class="title">${_htmlEscape(title)}</div>
    <div class="subtitle">${_htmlEscape(subtitle)}</div>
  </div>
  <table>
    <thead><tr>$thHtml</tr></thead>
    <tbody>$trHtml</tbody>
  </table>
  <script>window.onload = function() { window.print(); };</script>
</body>
</html>
''';

  final blob = html.Blob([htmlContent], 'text/html');
  final url = html.Url.createObjectUrlFromBlob(blob);
  html.window.open(url, '_blank');
}

Future<void> printSalarySlipPdf({
  required BuildContext context,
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
  bool downloadOnly = false,
  Uint8List? prebuiltPdfBytes,
}) async {
  if (downloadOnly) {
    try {
      final bytes = (prebuiltPdfBytes != null && prebuiltPdfBytes.isNotEmpty)
          ? prebuiltPdfBytes
          : await buildSalarySlipPdfBytes(
              hospitalName: hospitalName,
              employeeName: employeeName,
              employeeId: employeeId,
              department: department,
              designation: designation,
              salaryMonth: salaryMonth,
              presentDays: presentDays,
              paidLeave: paidLeave,
              unpaidLeave: unpaidLeave,
              approvedOtHours: approvedOtHours,
              monthlySalary: monthlySalary,
              otAmount: otAmount,
              employeePf: employeePf,
              leaveDeduction: leaveDeduction,
              netSalary: netSalary,
              paymentDate: paymentDate,
              paymentStatus: paymentStatus,
              payrollStatus: payrollStatus,
            );
      if (bytes.isEmpty) {
        throw Exception('Generated salary slip PDF is empty.');
      }
      final fileName = salarySlipFileName(employeeName, salaryMonth);
      final blob = html.Blob([bytes], 'application/pdf');
      final url = html.Url.createObjectUrlFromBlob(blob);
      final anchor = html.AnchorElement(href: url)
        ..setAttribute('download', fileName)
        ..style.display = 'none';
      html.document.body?.append(anchor);
      anchor.click();
      Future.delayed(const Duration(seconds: 3), () {
        anchor.remove();
        html.Url.revokeObjectUrl(url);
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Downloading $fileName'),
            backgroundColor: const Color(0xFF16A34A),
          ),
        );
      }
      return;
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to download salary slip PDF: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }
  }
  final htmlContent = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8" />
  <title>Salary Slip - ${_htmlEscape(employeeName)} - ${_htmlEscape(salaryMonth)}</title>
  <style>
    @page { size: A4; margin: 16mm; }
    body { font-family: Arial, sans-serif; color: #0f172a; margin: 0; padding: 16px; }
    .sheet { max-width: 760px; margin: 0 auto; border: 1px solid #cbd5e1; border-radius: 8px; padding: 24px; }
    .header { text-align: center; border-bottom: 2px solid #065D96; padding-bottom: 12px; margin-bottom: 18px; }
    .hospital { font-size: 20px; font-weight: 700; color: #065D96; }
    .doc-title { font-size: 14px; font-weight: 700; color: #334155; margin-top: 4px; letter-spacing: 0.5px; text-transform: uppercase; }
    .section-title { font-size: 12px; font-weight: 700; color: #065D96; text-transform: uppercase; margin: 14px 0 6px; border-bottom: 1px solid #e2e8f0; padding-bottom: 4px; }
    .grid { display: grid; grid-template-columns: 1fr 1fr; gap: 6px 24px; font-size: 12.5px; }
    .kv { display: flex; justify-content: space-between; padding: 3px 0; }
    .k { color: #64748b; }
    .v { font-weight: 600; color: #0f172a; }
    table { width: 100%; border-collapse: collapse; margin-top: 8px; font-size: 12.5px; }
    th { background: #f8fafc; text-align: left; padding: 8px 10px; border: 1px solid #cbd5e1; font-weight: 700; }
    td { padding: 8px 10px; border: 1px solid #e2e8f0; }
    .amt { text-align: right; font-weight: 600; }
    .net-box { margin-top: 14px; padding: 12px 14px; background: #f0f9ff; border: 1px solid #bae6fd; border-radius: 6px; display: flex; justify-content: space-between; align-items: center; }
    .net-label { font-size: 14px; font-weight: 700; color: #0f172a; }
    .net-val { font-size: 18px; font-weight: 800; color: #065D96; }
    .footer { margin-top: 24px; display: flex; justify-content: space-between; font-size: 11.5px; color: #64748b; }
    @media print { body { padding: 0; } .sheet { border: none; } }
  </style>
</head>
<body>
  <div class="sheet">
    <div class="header">
      <div class="hospital">${_htmlEscape(hospitalName)}</div>
      <div class="doc-title">Monthly Salary Slip — ${_htmlEscape(salaryMonth)}</div>
    </div>

    <div class="section-title">Employee Details</div>
    <div class="grid">
      <div class="kv"><span class="k">Employee Name</span><span class="v">${_htmlEscape(employeeName)}</span></div>
      <div class="kv"><span class="k">Employee ID</span><span class="v">${_htmlEscape(employeeId)}</span></div>
      <div class="kv"><span class="k">Department</span><span class="v">${_htmlEscape(department)}</span></div>
      <div class="kv"><span class="k">Designation</span><span class="v">${_htmlEscape(designation)}</span></div>
      <div class="kv"><span class="k">Salary Month</span><span class="v">${_htmlEscape(salaryMonth)}</span></div>
      <div class="kv"><span class="k">Payroll Status</span><span class="v">${_htmlEscape(payrollStatus)}</span></div>
    </div>

    <div class="section-title">Attendance Details</div>
    <div class="grid">
      <div class="kv"><span class="k">Present Days</span><span class="v">${_htmlEscape(presentDays)}</span></div>
      <div class="kv"><span class="k">Paid Leave</span><span class="v">${_htmlEscape(paidLeave)}</span></div>
      <div class="kv"><span class="k">Unpaid Leave</span><span class="v">${_htmlEscape(unpaidLeave)}</span></div>
      <div class="kv"><span class="k">Approved OT Hours</span><span class="v">${_htmlEscape(approvedOtHours)}</span></div>
    </div>

    <div class="section-title">Salary Details</div>
    <table>
      <thead>
        <tr>
          <th>Earnings</th>
          <th class="amt">Amount</th>
          <th>Deductions</th>
          <th class="amt">Amount</th>
        </tr>
      </thead>
      <tbody>
        <tr>
          <td>Fixed Monthly Salary</td>
          <td class="amt">${_htmlEscape(monthlySalary)}</td>
          <td>Employee PF</td>
          <td class="amt">${_htmlEscape(employeePf)}</td>
        </tr>
        <tr>
          <td>Approved OT Amount</td>
          <td class="amt">${_htmlEscape(otAmount)}</td>
          <td>Unpaid Leave Deduction</td>
          <td class="amt">${_htmlEscape(leaveDeduction)}</td>
        </tr>
      </tbody>
    </table>

    <div class="net-box">
      <span class="net-label">Net Salary Payable (Monthly Salary + OT − PF − Unpaid Leave)</span>
      <span class="net-val">${_htmlEscape(netSalary)}</span>
    </div>

    <div class="section-title">Payment Details</div>
    <div class="grid">
      <div class="kv"><span class="k">Payment Status</span><span class="v">${_htmlEscape(paymentStatus)}</span></div>
      <div class="kv"><span class="k">Payment Date</span><span class="v">${_htmlEscape(paymentDate)}</span></div>
    </div>

    <div class="footer">
      <span>System-generated salary slip</span>
      <span>Authorized Signatory</span>
    </div>
  </div>
  <script>window.onload = function() { window.print(); };</script>
</body>
</html>
''';

  final blob = html.Blob([htmlContent], 'text/html');
  final url = html.Url.createObjectUrlFromBlob(blob);
  html.window.open(url, '_blank');
}

