import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// Native (Android / iOS) camera capture using the device camera.
Future<Uint8List?> showInbuiltCameraCaptureDialog(BuildContext context) async {
  try {
    final picker = ImagePicker();
    final photo = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 85,
      maxWidth: 1600,
      maxHeight: 1600,
    );
    if (photo == null) return null;
    return await photo.readAsBytes();
  } catch (e) {
    debugPrint('[SPMC-CAM] Camera capture error: $e');
    return null;
  }
}
