// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:convert';
import 'package:flutter/material.dart';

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

