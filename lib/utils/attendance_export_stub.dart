import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'salary_slip_pdf.dart';

String _csvEscape(String value) {
  final escaped = value.replaceAll('"', '""');
  if (escaped.contains(',') || escaped.contains('"') || escaped.contains('\n')) {
    return '"$escaped"';
  }
  return escaped;
}

void exportAttendanceCsv({
  required BuildContext context,
  required String filename,
  required List<String> headers,
  required List<List<String>> rows,
}) {
  final buffer = StringBuffer();
  buffer.writeln(headers.map(_csvEscape).join(','));
  for (final row in rows) {
    buffer.writeln(row.map(_csvEscape).join(','));
  }
  Clipboard.setData(ClipboardData(text: buffer.toString()));
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text('CSV report copied to clipboard ($filename.csv).'),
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
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      content: Text('Print / PDF export is available in the Web Admin Portal.'),
      backgroundColor: Colors.orange,
    ),
  );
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
    final fileName = salarySlipFileName(employeeName, salaryMonth);
    if (downloadOnly) {
      final shared = await Printing.sharePdf(bytes: bytes, filename: fileName);
      if (!shared) {
        await Printing.layoutPdf(onLayout: (_) async => bytes, name: fileName);
      }
    } else {
      await Printing.layoutPdf(onLayout: (_) async => bytes, name: fileName);
    }
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Failed to generate salary slip PDF: $e'),
        backgroundColor: Colors.red,
      ),
    );
  }
}

