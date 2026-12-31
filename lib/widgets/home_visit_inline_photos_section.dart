import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../config/api_config.dart';
import '../services/home_visit_service.dart';
import '../services/media_service.dart';
import '../utils/app_theme.dart';
import '../utils/home_visit_i18n.dart';
import 'camera_capture_dialog.dart';

/// Inline Photo Evidence upload & gallery widget for the single-page
/// Voice-First Home Visit screen. Reuses MediaService + HomeVisitService.
class HomeVisitInlinePhotosSection extends StatefulWidget {
  final int visitId;
  final bool isReadOnly;
  final List<Map<String, dynamic>> photos;
  final VoidCallback onUpdated;
  final void Function(String message, {bool isError})? onToast;

  const HomeVisitInlinePhotosSection({
    super.key,
    required this.visitId,
    this.isReadOnly = false,
    required this.photos,
    required this.onUpdated,
    this.onToast,
  });

  @override
  State<HomeVisitInlinePhotosSection> createState() =>
      _HomeVisitInlinePhotosSectionState();
}

class _HomeVisitInlinePhotosSectionState
    extends State<HomeVisitInlinePhotosSection> {
  final HomeVisitService _service = HomeVisitService();
  final TextEditingController _captionCtrl = TextEditingController();
  static const int _maxPhotosPerVisit = 10;
  static const int _maxPhotoBytes = 5 * 1024 * 1024; // 5 MB
  static const List<String> _allowedExtensions = ['jpg', 'jpeg', 'png', 'webp'];
  static const List<String> _categories = [
    'Pre-Dressing',
    'Post-Dressing',
    'Procedure',
    'General',
  ];

  String _selectedCategory = 'General';
  Uint8List? _pickedBytes;
  String? _pickedName;
  bool _isUploading = false;
  int? _deletingId;

  @override
  void dispose() {
    _captionCtrl.dispose();
    super.dispose();
  }

  String _resolveUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('data:')) {
      return trimmed;
    }
    final root = ApiEndpoints.baseUrl.replaceFirst(RegExp(r'/api/?$'), '');
    if (trimmed.startsWith('/')) return '$root$trimmed';
    return '$root/$trimmed';
  }

  String _formatTime(dynamic raw) {
    if (raw == null) return '';
    try {
      final dt = DateTime.parse(raw.toString()).toLocal();
      return DateFormat('dd MMM, hh:mm a').format(dt);
    } catch (_) {
      return '';
    }
  }

  bool _hasValidImageHeader(Uint8List bytes) {
    if (bytes.lengthInBytes < 4) return false;
    // JPEG (FF D8 FF)
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) return true;
    // PNG (89 50 4E 47)
    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return true;
    }
    // WEBP (RIFF....WEBP)
    if (bytes.lengthInBytes >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return true;
    }
    return false;
  }

  String? _validateSelectedPhoto(Uint8List bytes, String fileName) {
    if (widget.photos.length >= _maxPhotosPerVisit) {
      return context.hv(
        'Maximum $_maxPhotosPerVisit photos allowed per visit. Delete an existing photo to upload another.',
        'ஒரு வருகைக்கு அதிகபட்சம் $_maxPhotosPerVisit புகைப்படங்கள் மட்டுமே அனுமதிக்கப்படும்.',
      );
    }
    final dotIdx = fileName.lastIndexOf('.');
    final ext = dotIdx >= 0 ? fileName.substring(dotIdx + 1).toLowerCase() : '';
    if (!_allowedExtensions.contains(ext) || !_hasValidImageHeader(bytes)) {
      return context.hv(
        'Unsupported file format (${ext.isEmpty ? 'unknown' : '.$ext'}). Only JPG, JPEG, PNG, or WEBP images are allowed.',
        'ஆதரிக்கப்படாத கோப்பு வடிவம். JPG, JPEG, PNG அல்லது WEBP படங்கள் மட்டுமே அனுமதிக்கப்படும்.',
      );
    }
    if (bytes.lengthInBytes > _maxPhotoBytes) {
      final mb = (bytes.lengthInBytes / (1024 * 1024)).toStringAsFixed(1);
      return context.hv(
        'Photo size ($mb MB) exceeds the maximum allowed limit of 5 MB.',
        'புகைப்படத்தின் அளவு ($mb MB) அதிகபட்ச 5 MB வரம்பை மீறுகிறது.',
      );
    }
    return null;
  }

  Future<void> _captureFromCamera() async {
    if (widget.photos.length >= _maxPhotosPerVisit) {
      widget.onToast?.call(
        context.hv(
          'Maximum $_maxPhotosPerVisit photos allowed per visit. Delete an existing photo to upload another.',
          'ஒரு வருகைக்கு அதிகபட்சம் $_maxPhotosPerVisit புகைப்படங்கள் மட்டுமே அனுமதிக்கப்படும்.',
        ),
        isError: true,
      );
      return;
    }
    final bytes = await showInbuiltCameraCaptureDialog(context);
    if (bytes != null && bytes.isNotEmpty && mounted) {
      final name =
          'camera_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.jpg';
      final err = _validateSelectedPhoto(bytes, name);
      if (err != null) {
        widget.onToast?.call(err, isError: true);
        return;
      }
      setState(() {
        _pickedBytes = bytes;
        _pickedName = name;
      });
    }
  }

  void _previewSelectedPhoto() {
    final bytes = _pickedBytes;
    if (bytes == null) return;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        backgroundColor: Colors.black,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.78,
                maxWidth: MediaQuery.of(ctx).size.width * 0.94,
              ),
              child: InteractiveViewer(
                child: Center(
                  child: Image.memory(bytes, fit: BoxFit.contain),
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _removeSelectedPhoto() {
    if (_isUploading) return;
    setState(() {
      _pickedBytes = null;
      _pickedName = null;
    });
  }

  Future<void> _pickPhoto() async {
    if (widget.photos.length >= _maxPhotosPerVisit) {
      widget.onToast?.call(
        context.hv(
          'Maximum $_maxPhotosPerVisit photos allowed per visit. Delete an existing photo to upload another.',
          'ஒரு வருகைக்கு அதிகபட்சம் $_maxPhotosPerVisit புகைப்படங்கள் மட்டுமே அனுமதிக்கப்படும்.',
        ),
        isError: true,
      );
      return;
    }
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: _allowedExtensions,
        withData: true,
      );
      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        if (file.bytes != null) {
          final err = _validateSelectedPhoto(file.bytes!, file.name);
          if (err != null) {
            if (mounted) {
              widget.onToast?.call(err, isError: true);
            }
            return;
          }
          setState(() {
            _pickedBytes = file.bytes;
            _pickedName = file.name;
          });
        }
      }
    } catch (e) {
      widget.onToast?.call(
        context.hv('Could not pick photo: $e', 'புகைப்படத்தைத் தேர்ந்தெடுக்க முடியவில்லை: $e'),
        isError: true,
      );
    }
  }

  Future<void> _uploadPhoto() async {
    if (_pickedBytes == null) {
      widget.onToast?.call(
        context.hv('Please pick a photo first.', 'முதலில் ஒரு புகைப்படத்தைத் தேர்ந்தெடுக்கவும்.'),
        isError: true,
      );
      return;
    }
    final err = _validateSelectedPhoto(_pickedBytes!, _pickedName ?? 'photo.jpg');
    if (err != null) {
      widget.onToast?.call(err, isError: true);
      return;
    }
    setState(() => _isUploading = true);
    try {
      String? uploadedUrl;
      try {
        uploadedUrl = await MediaService.uploadToCloudinary(
          fileBytes: _pickedBytes!,
          fileName: _pickedName ?? 'photo.jpg',
          folder: 'Home Visit',
        );
      } catch (e) {
        debugPrint('Media upload fallback: $e');
      }

      final photoPath = uploadedUrl ??
          'uploads/evidence_${DateTime.now().millisecondsSinceEpoch}_${_pickedName ?? "photo.jpg"}';

      await _service.uploadPhotoEvidence(
        widget.visitId,
        photoPath,
        _selectedCategory,
        _captionCtrl.text.trim(),
      );

      if (!mounted) return;
      setState(() {
        _pickedBytes = null;
        _pickedName = null;
        _captionCtrl.clear();
        _isUploading = false;
      });
      widget.onToast?.call(
        context.hv('Photo uploaded successfully.', 'புகைப்படம் வெற்றிகரமாகப் பதிவேற்றப்பட்டது.'),
      );
      widget.onUpdated();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploading = false);
      widget.onToast?.call(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  Future<void> _deletePhoto(int photoId) async {
    setState(() => _deletingId = photoId);
    try {
      await _service.deletePhotoEvidence(widget.visitId, photoId);
      widget.onToast?.call(
        context.hv('Photo deleted.', 'புகைப்படம் நீக்கப்பட்டது.'),
      );
      widget.onUpdated();
    } catch (e) {
      widget.onToast?.call(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _deletingId = null);
    }
  }

  Color _categoryColor(String cat) {
    switch (cat.trim().toLowerCase()) {
      case 'pre-dressing':
        return const Color(0xFFB45309);
      case 'post-dressing':
        return const Color(0xFF15803D);
      case 'procedure':
        return const Color(0xFF1D4ED8);
      default:
        return const Color(0xFF7E22CE);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!widget.isReadOnly) ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: _categories.map((cat) {
              final selected = _selectedCategory == cat;
              return ChoiceChip(
                label: Text(
                  context.hvPhotoCategory(cat),
                  style: const TextStyle(fontSize: 11.5),
                ),
                selected: selected,
                showCheckmark: false,
                selectedColor: const Color(0xFF9333EA),
                backgroundColor: Colors.white,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : AppTheme.textPrimaryColor,
                  fontWeight: FontWeight.w600,
                ),
                side: BorderSide(
                  color: selected
                      ? const Color(0xFF9333EA)
                      : const Color(0xFFCBD5E1),
                ),
                visualDensity: VisualDensity.compact,
                onSelected: (_) => setState(() => _selectedCategory = cat),
              );
            }).toList(),
          ),
          const SizedBox(height: 6),
          Text(
            context.hv(
              'Selected Category for Next Upload: ${context.hvPhotoCategory(_selectedCategory)}',
              'அடுத்த பதிவேற்றத்திற்கான வகை: ${context.hvPhotoCategory(_selectedCategory)}',
            ),
            style: TextStyle(
              fontSize: 11,
              color: _categoryColor(_selectedCategory),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            context.hv(
              'Uploaded ${widget.photos.length}/$_maxPhotosPerVisit photos • JPG, PNG, WEBP only • Max 5 MB per photo',
              'பதிவேற்றியவை ${widget.photos.length}/$_maxPhotosPerVisit • JPG, PNG, WEBP மட்டும் • அதிகபட்சம் 5 MB',
            ),
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            context.hv(
              'Photo Caption (optional)',
              'புகைப்பட விளக்கம் (விருப்பத்திற்குரியது)',
            ),
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimaryColor,
            ),
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, constraints) {
              final captionField = SizedBox(
                height: 42,
                child: TextField(
                  controller: _captionCtrl,
                  decoration: InputDecoration(
                    hintText: context.hv(
                      'e.g. Clean dressing post-care',
                      'எ.கா. சுத்தமான கட்டு பராமரிப்புக்குப் பின்',
                    ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                  ),
                ),
              );

              final takePhotoBtn = SizedBox(
                height: 42,
                child: ElevatedButton.icon(
                  onPressed: _isUploading ? null : _captureFromCamera,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF9333EA),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  icon: const Icon(Icons.camera_alt_rounded, size: 16),
                  label: Text(context.hv('Take Photo', 'கேமரா படம்')),
                ),
              );

              final selectPhotoBtn = SizedBox(
                height: 42,
                child: OutlinedButton.icon(
                  onPressed: _isUploading ? null : _pickPhoto,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                  label: Text(
                    _pickedName == null
                        ? context.hv('Select Photo', 'புகைப்படம் தேர்வு')
                        : context.hv('Change', 'மாற்று'),
                  ),
                ),
              );

              if (constraints.maxWidth >= 560) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: captionField),
                    const SizedBox(width: 8),
                    takePhotoBtn,
                    const SizedBox(width: 8),
                    selectPhotoBtn,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  captionField,
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: takePhotoBtn),
                      const SizedBox(width: 8),
                      Expanded(child: selectPhotoBtn),
                    ],
                  ),
                ],
              );
            },
          ),
          if (_pickedBytes != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFAF5FF),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFD8B4FE)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: _previewSelectedPhoto,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(
                            _pickedBytes!,
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _pickedName ?? context.hv('Selected image', 'தேர்ந்தெடுக்கப்பட்ட படம்'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${context.hv('Category', 'வகை')}: ${context.hvPhotoCategory(_selectedCategory)}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF6B21A8),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _previewSelectedPhoto,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          side: const BorderSide(color: Color(0xFF9333EA)),
                          foregroundColor: const Color(0xFF7E22CE),
                          textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                        icon: const Icon(Icons.visibility_outlined, size: 14),
                        label: Text(context.hv('Preview', 'முன்னோட்டம்')),
                      ),
                      OutlinedButton.icon(
                        onPressed: _isUploading ? null : _removeSelectedPhoto,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          side: const BorderSide(color: Color(0xFFDC2626)),
                          foregroundColor: const Color(0xFFDC2626),
                          textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                        icon: const Icon(Icons.delete_outline_rounded, size: 14),
                        label: Text(context.hv('Remove', 'நீக்கு')),
                      ),
                      ElevatedButton.icon(
                        onPressed: _isUploading ? null : _uploadPhoto,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF9333EA),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                        ),
                        icon: _isUploading
                            ? const SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.cloud_upload_outlined, size: 14),
                        label: Text(_isUploading
                            ? context.hv('Uploading...', 'பதிவேற்றுகிறது...')
                            : context.hv('Upload', 'பதிவேற்று')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            context.hv(
              'Uploaded ${widget.photos.length}/$_maxPhotosPerVisit photos • JPG, PNG, WEBP only • Max 5 MB per photo',
              'பதிவேற்றியவை ${widget.photos.length}/$_maxPhotosPerVisit • JPG, PNG, WEBP மட்டும் • அதிகபட்சம் 5 MB',
            ),
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
        ],

        if (widget.photos.isEmpty)
          Text(
            context.hv('No photo evidence uploaded yet.', 'புகைப்பட ஆதாரம் இன்னும் பதிவேற்றப்படவில்லை.'),
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
          )
        else
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: widget.photos.map((p) {
              final id = p['id'] is int ? p['id'] as int : 0;
              final url = _resolveUrl((p['photo_url'] ?? '').toString());
              final rawCat = (p['category'] ?? '').toString().trim();
              final cat = rawCat.isNotEmpty ? rawCat : 'General';
              final catColor = _categoryColor(cat);
              final caption = (p['caption'] ?? '').toString();
              final time = _formatTime(p['captured_at'] ?? p['created_at']);
              return Container(
                width: 164,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Stack(
                      children: [
                        SizedBox(
                          height: 104,
                          width: double.infinity,
                          child: Image.network(
                            url,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              color: const Color(0xFFF1F5F9),
                              child: const Icon(
                                Icons.broken_image_outlined,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 4,
                          left: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: catColor.withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              context.hvPhotoCategory(cat),
                              style: const TextStyle(
                                fontSize: 9.5,
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        if (!widget.isReadOnly && id > 0)
                          Positioned(
                            top: 2,
                            right: 2,
                            child: Material(
                              color: Colors.black54,
                              shape: const CircleBorder(),
                              child: InkWell(
                                onTap: _deletingId == id
                                    ? null
                                    : () => _deletePhoto(id),
                                customBorder: const CircleBorder(),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: _deletingId == id
                                      ? const SizedBox(
                                          width: 12,
                                          height: 12,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 1.5,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.delete_outline,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.all(6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.hvPhotoCategory(cat),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: catColor,
                            ),
                          ),
                          if (caption.isNotEmpty)
                            Text(
                              caption,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          if (time.isNotEmpty)
                            Text(
                              time,
                              style: const TextStyle(
                                fontSize: 10,
                                color: Color(0xFF64748B),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}
