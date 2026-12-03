import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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

