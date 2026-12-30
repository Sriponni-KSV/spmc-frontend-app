// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:convert';
import 'dart:html' as html;
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../utils/home_visit_i18n.dart';

/// Opens an inbuilt live camera capture modal using the browser's
/// `navigator.mediaDevices.getUserMedia` API. Returns captured JPEG bytes,
/// or `null` if cancelled or unavailable.
Future<Uint8List?> showInbuiltCameraCaptureDialog(BuildContext context) {
  final parentLocale = context.hvLocale;
  return showDialog<Uint8List>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => Localizations.override(
      context: ctx,
      locale: parentLocale,
      child: const _WebCameraCaptureDialog(),
    ),
  );
}

class _WebCameraCaptureDialog extends StatefulWidget {
  const _WebCameraCaptureDialog();

  @override
  State<_WebCameraCaptureDialog> createState() =>
      _WebCameraCaptureDialogState();
}

class _WebCameraCaptureDialogState extends State<_WebCameraCaptureDialog> {
  static int _viewCounter = 0;

  late final String _viewType;
  html.VideoElement? _videoEl;
  html.MediaStream? _stream;
  bool _isInitializing = true;
  bool _useFrontCamera = false;
  String? _errorText;
  Uint8List? _capturedBytes;

  @override
  void initState() {
    super.initState();
    _viewCounter += 1;
    _viewType = 'spmc-inbuilt-camera-$_viewCounter';
    _videoEl = html.VideoElement()
      ..autoplay = true
      ..muted = true
      ..setAttribute('playsinline', 'true')
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.objectFit = 'cover'
      ..style.borderRadius = '10px'
      ..style.backgroundColor = '#0F172A';

    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => _videoEl!,
    );

    _startCamera();
  }

  Future<void> _startCamera() async {
    _stopStream();
    if (!mounted) return;
    setState(() {
      _isInitializing = true;
      _errorText = null;
    });

    try {
      final mediaDevices = html.window.navigator.mediaDevices;
      if (mediaDevices == null) {
        if (mounted) {
          setState(() {
            _isInitializing = false;
            _errorText = context.hv(
              'Camera API is not available in this browser.',
              'இந்த உலாவியில் கேமரா வசதி கிடைக்கவில்லை.',
            );
          });
        }
        return;
      }

      final constraints = <String, dynamic>{
        'video': {
          'facingMode': _useFrontCamera ? 'user' : 'environment',
          'width': {'ideal': 1280},
          'height': {'ideal': 720},
        },
        'audio': false,
      };

      html.MediaStream stream;
      try {
        stream = await mediaDevices.getUserMedia(constraints);
      } catch (_) {
        // Fallback to any available camera (e.g., laptop webcam)
        stream = await mediaDevices.getUserMedia({
          'video': true,
          'audio': false,
        });
      }

      if (!mounted) {
        for (final t in stream.getTracks()) {
          t.stop();
        }
        return;
      }

      _stream = stream;
      _videoEl?.srcObject = stream;
      await _videoEl?.play();

      if (mounted) {
        setState(() {
          _isInitializing = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isInitializing = false;
          _errorText = context.hv(
            'Could not access camera. Please allow camera permission in your browser.',
            'கேமராவை அணுக முடியவில்லை. உலாவியில் கேமரா அனுமதியை வழங்கவும்.',
          );
        });
      }
    }
  }

  void _stopStream() {
    final stream = _stream;
    if (stream != null) {
      for (final track in stream.getTracks()) {
        try {
          track.stop();
        } catch (_) {}
      }
      _stream = null;
    }
    try {
      _videoEl?.srcObject = null;
    } catch (_) {}
  }

  void _captureFrame() {
    final video = _videoEl;
    if (video == null || video.videoWidth == 0 || video.videoHeight == 0) {
      return;
    }
    final canvas = html.CanvasElement(
      width: video.videoWidth,
      height: video.videoHeight,
    );
    final ctx = canvas.context2D;
    ctx.drawImage(video, 0, 0);
    final dataUrl = canvas.toDataUrl('image/jpeg', 0.88);
    final base64Str = dataUrl.split(',').last;
    final bytes = base64Decode(base64Str);
    _stopStream();
    setState(() {
      _capturedBytes = bytes;
    });
  }

  void _retake() {
    setState(() {
      _capturedBytes = null;
    });
    _startCamera();
  }

  void _flipCamera() {
    setState(() {
      _useFrontCamera = !_useFrontCamera;
    });
    _startCamera();
  }

  @override
  void dispose() {
    _stopStream();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasPreview = _capturedBytes != null;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titlePadding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      title: Row(
        children: [
          const Icon(Icons.camera_alt_rounded, color: Color(0xFF9333EA)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.hv('Inbuilt Camera Capture', 'நேரடி கேமரா படம் பிடித்தல்'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          if (!hasPreview && _errorText == null)
            IconButton(
              tooltip: context.hv('Switch Camera', 'கேமராவை மாற்று'),
              onPressed: _isInitializing ? null : _flipCamera,
              icon: const Icon(Icons.cameraswitch_outlined),
            ),
          IconButton(
            tooltip: context.hv('Close', 'வெளியேறு'),
            onPressed: () {
              _stopStream();
              Navigator.of(context).pop();
            },
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: AspectRatio(
          aspectRatio: 4 / 3,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(12),
            ),
            clipBehavior: Clip.antiAlias,
            child: hasPreview
                ? Image.memory(_capturedBytes!, fit: BoxFit.contain)
                : _errorText != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.videocam_off_outlined,
                                  color: Colors.white70, size: 42),
                              const SizedBox(height: 10),
                              Text(
                                _errorText!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 13),
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: _startCamera,
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  side: const BorderSide(color: Colors.white54),
                                ),
                                icon: const Icon(Icons.refresh, size: 16),
                                label: Text(context.hv('Retry', 'மீண்டும் முயற்சி')),
                              ),
                            ],
                          ),
                        ),
                      )
                    : Stack(
                        fit: StackFit.expand,
                        children: [
                          HtmlElementView(viewType: _viewType),
                          if (_isInitializing)
                            Container(
                              color: const Color(0xFF0F172A),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const CircularProgressIndicator(
                                        color: Colors.white),
                                    const SizedBox(height: 10),
                                    Text(
                                      context.hv(
                                        'Opening camera...',
                                        'கேமரா திறக்கிறது...',
                                      ),
                                      style: const TextStyle(
                                          color: Colors.white70, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      actions: hasPreview
          ? [
              OutlinedButton.icon(
                onPressed: _retake,
                icon: const Icon(Icons.replay_rounded, size: 17),
                label: Text(context.hv('Retake', 'மீண்டும் எடு')),
              ),
              ElevatedButton.icon(
                onPressed: () => Navigator.of(context).pop(_capturedBytes),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF16A34A),
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.check_rounded, size: 17),
                label: Text(context.hv('Use Photo', 'படத்தைப் பயன்படுத்து')),
              ),
            ]
          : [
              TextButton(
                onPressed: () {
                  _stopStream();
                  Navigator.of(context).pop();
                },
                child: Text(context.hv('Cancel', 'ரத்து செய்')),
              ),
              ElevatedButton.icon(
                onPressed: (_isInitializing || _errorText != null)
                    ? null
                    : _captureFrame,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.camera_alt_rounded, size: 18),
                label: Text(context.hv('Capture Photo', 'படம் எடு')),
              ),
            ],
    );
  }
}
