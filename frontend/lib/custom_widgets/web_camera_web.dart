// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:convert';
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

Future<XFile?> captureWebCamera(BuildContext context) async {
  html.MediaStream? stream;
  try {
    final mediaDevices = html.window.navigator.mediaDevices;
    if (mediaDevices == null) {
      throw Exception('Camera API is not supported in this browser.');
    }
    stream = await mediaDevices.getUserMedia({
      'video': {
        'facingMode': 'user',
        'width': {'ideal': 1280},
        'height': {'ideal': 720},
      },
      'audio': false,
    });
  } catch (e) {
    throw Exception('Unable to access webcam: ${e.toString().replaceAll("Exception: ", "")}');
  }

  final viewType = 'webcam-view-${DateTime.now().microsecondsSinceEpoch}';
  final videoElement = html.VideoElement()
    ..autoplay = true
    ..muted = true
    ..style.width = '100%'
    ..style.height = '100%'
    ..style.objectFit = 'cover';
  videoElement.srcObject = stream;

  // Register view factory for Flutter Web HtmlElementView
  ui_web.platformViewRegistry.registerViewFactory(
    viewType,
    (int viewId) => videoElement,
  );

  XFile? capturedFile;

  if (!context.mounted) {
    stream.getTracks().forEach((track) => track.stop());
    return null;
  }

  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.videocam_rounded, color: Color(0xFF5D1F00)),
            const SizedBox(width: 8),
            const Text(
              'Live Webcam Capture',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const Spacer(),
            IconButton(
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 480,
                  height: 320,
                  color: Colors.black,
                  child: HtmlElementView(viewType: viewType),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Position your pet in the frame and tap Capture Photo.',
                style: TextStyle(fontSize: 13, color: Colors.black54),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF5D1F00),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            ),
            onPressed: () {
              try {
                final width = videoElement.videoWidth > 0
                    ? videoElement.videoWidth
                    : 1280;
                final height = videoElement.videoHeight > 0
                    ? videoElement.videoHeight
                    : 720;
                final canvas = html.CanvasElement(width: width, height: height);
                final ctx = canvas.context2D;
                ctx.drawImage(videoElement, 0, 0);
                final dataUrl = canvas.toDataUrl('image/jpeg', 0.85);
                final base64String = dataUrl.split(',').last;
                final bytes = base64Decode(base64String);

                capturedFile = XFile.fromData(
                  bytes,
                  name:
                      'camera_${DateTime.now().millisecondsSinceEpoch}.jpg',
                  mimeType: 'image/jpeg',
                );
              } catch (e) {
                debugPrint('Error snapping frame from webcam: $e');
              }
              Navigator.of(dialogContext).pop();
            },
            icon: const Icon(Icons.camera_alt_rounded, size: 18),
            label: const Text('Capture Photo'),
          ),
        ],
      );
    },
  );

  // Clean up streams
  stream.getTracks().forEach((track) => track.stop());
  videoElement.srcObject = null;

  return capturedFile;
}
