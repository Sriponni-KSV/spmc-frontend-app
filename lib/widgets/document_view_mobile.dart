import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens a document in external application / browser tab on mobile/desktop.
Future<void> openDocumentInNewTab(
  String url,
  String title, {
  List<int>? bytes,
  String? fileName,
}) async {
  if (url.isNotEmpty) {
    try {
      final uri = Uri.parse(url);
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        await launchUrl(
          uri,
          mode: LaunchMode.inAppBrowserView,
        );
      }
    } catch (e) {
      debugPrint('Error launching document URL: $e');
    }
  }
}

/// Mobile implementation: shows a modal dialog with interactive image zoom or PDF launcher.
void showDocumentViewer(
  BuildContext context,
  String url,
  String title, {
  List<int>? bytes,
  String? fileName,
}) {
  final isImage = _isImage(url: url, fileName: fileName);
  final isLocal = bytes != null && bytes.isNotEmpty;

  showDialog(
    context: context,
    builder: (ctx) {
      final media = MediaQuery.of(ctx);
      return Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: SizedBox(
          width: media.size.width * 0.95,
          height: media.size.height * 0.75,
          child: Column(
            children: [
              // Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                color: const Color(0xFFF8FAFC),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F5A8E),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (url.isNotEmpty)
                      IconButton(
                        tooltip: 'Open in browser',
                        icon: const Icon(Icons.open_in_new, color: Color(0xFF0F5A8E), size: 20),
                        onPressed: () => openDocumentInNewTab(url, title),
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
              // Body
              Expanded(
                child: Container(
                  color: Colors.black.withOpacity(0.03),
                  child: isImage
                      ? InteractiveViewer(
                          panEnabled: true,
                          minScale: 0.8,
                          maxScale: 4.0,
                          child: Center(
                            child: isLocal
                                ? Image.memory(
                                    Uint8List.fromList(bytes),
                                    fit: BoxFit.contain,
                                  )
                                : Image.network(
                                    url,
                                    fit: BoxFit.contain,
                                    loadingBuilder: (context, child, loadingProgress) {
                                      if (loadingProgress == null) return child;
                                      return Center(
                                        child: CircularProgressIndicator(
                                          value: loadingProgress.expectedTotalBytes != null
                                              ? loadingProgress.cumulativeBytesLoaded /
                                                  (loadingProgress.expectedTotalBytes ?? 1)
                                              : null,
                                        ),
                                      );
                                    },
                                    errorBuilder: (context, error, stackTrace) {
                                      return Center(
                                        child: Padding(
                                          padding: const EdgeInsets.all(24.0),
                                          child: Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              const Icon(Icons.broken_image_outlined, size: 48, color: Colors.grey),
                                              const SizedBox(height: 12),
                                              const Text(
                                                'Could not display image inline.',
                                                style: TextStyle(color: Colors.black54, fontSize: 13),
                                              ),
                                              if (url.isNotEmpty) ...[
                                                const SizedBox(height: 12),
                                                ElevatedButton.icon(
                                                  onPressed: () => openDocumentInNewTab(url, title),
                                                  icon: const Icon(Icons.open_in_new, size: 16),
                                                  label: const Text('Open Externally'),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        )
                      : _MobilePdfViewerBody(
                          url: url,
                          title: title,
                          bytes: bytes,
                          fileName: fileName,
                        ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _MobilePdfViewerBody extends StatefulWidget {
  final String url;
  final String title;
  final List<int>? bytes;
  final String? fileName;

  const _MobilePdfViewerBody({
    required this.url,
    required this.title,
    this.bytes,
    this.fileName,
  });

  @override
  State<_MobilePdfViewerBody> createState() => _MobilePdfViewerBodyState();
}

class _MobilePdfViewerBodyState extends State<_MobilePdfViewerBody> {
  Uint8List? _pdfBytes;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPdf();
  }

  Future<void> _loadPdf() async {
    if (widget.bytes != null && widget.bytes!.isNotEmpty) {
      setState(() {
        _pdfBytes = Uint8List.fromList(widget.bytes!);
        _isLoading = false;
      });
      return;
    }
    if (widget.url.trim().isEmpty) {
      setState(() {
        _isLoading = false;
        _error = 'No PDF URL or data available.';
      });
      return;
    }
    try {
      final res = await http.get(Uri.parse(widget.url));
      if (!mounted) return;
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        setState(() {
          _pdfBytes = res.bodyBytes;
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
          _error = 'Failed to load PDF (HTTP ${res.statusCode}).';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Could not load PDF inline: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_pdfBytes == null || _error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.picture_as_pdf, size: 52, color: Colors.red),
              const SizedBox(height: 12),
              Text(
                _error ?? 'Could not display PDF inline.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Colors.black54),
              ),
              if (widget.url.isNotEmpty) ...[
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => openDocumentInNewTab(widget.url, widget.title),
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: const Text('Open in External Viewer'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F5A8E),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final safeFileName = (widget.fileName ?? widget.title)
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');

    return PdfPreview(
      build: (_) async => _pdfBytes!,
      canChangePageFormat: false,
      canChangeOrientation: false,
      canDebug: false,
      allowPrinting: true,
      allowSharing: true,
      pdfFileName: safeFileName.endsWith('.pdf') ? safeFileName : '$safeFileName.pdf',
      loadingWidget: const Center(child: CircularProgressIndicator()),
    );
  }
}

String _resolveTarget({String? url, String? fileName}) {
  if (fileName != null && fileName.trim().isNotEmpty) {
    return fileName.trim().split('?').first.toLowerCase();
  }
  if (url != null && url.trim().isNotEmpty) {
    return url.trim().split('?').first.toLowerCase();
  }
  return '';
}

bool _isImage({String? url, String? fileName}) {
  final target = _resolveTarget(url: url, fileName: fileName);
  if (target.endsWith('.jpg') ||
      target.endsWith('.jpeg') ||
      target.endsWith('.png') ||
      target.endsWith('.gif') ||
      target.endsWith('.webp') ||
      target.endsWith('.bmp')) {
    return true;
  }
  // If Cloudinary URL contains /image/upload/ and does not end in .pdf
  if (target.contains('/image/upload/') && !target.contains('.pdf')) {
    return true;
  }
  return false;
}
