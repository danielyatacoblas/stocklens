import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';

import '../../domain/device.dart';
import '../../domain/entities/frame.dart';

/// Live frames from the back camera via the `camera` plugin (CameraX on
/// Android). Frames are copied out of the plugin so they can be sent to the
/// worker isolate; the preview is rendered by the plugin's texture.
class CameraFrameSource implements FrameSource {
  CameraFrameSource._(this._controller);

  final CameraController _controller;
  Future<void> Function()? _stopStream;

  /// Throws [CameraException] (e.g. `CameraAccessDenied`) or [StateError]
  /// when the device has no camera.
  static Future<FrameSource> open(String resolution) async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) throw StateError('No camera on this device');
    final camera = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );
    final controller = CameraController(
      camera,
      switch (resolution) {
        'low' => ResolutionPreset.low,
        'high' => ResolutionPreset.high,
        _ => ResolutionPreset.medium,
      },
      enableAudio: false,
      imageFormatGroup: Platform.isIOS
          ? ImageFormatGroup.bgra8888
          : ImageFormatGroup.yuv420,
    );
    await controller.initialize();
    return CameraFrameSource._(controller);
  }

  @override
  String get name => 'Back camera';

  @override
  bool get isLive => true;

  @override
  Future<void> start(void Function(FrameData frame) onFrame) async {
    final rotation = _controller.description.sensorOrientation;
    await _controller.startImageStream(
      (image) => onFrame(fromCameraImage(image, rotation)),
    );
    _stopStream = _controller.stopImageStream;
  }

  @override
  Future<void> stop() async {
    final s = _stopStream;
    _stopStream = null;
    if (s != null && _controller.value.isStreamingImages) await s();
  }

  @override
  Widget buildPreview(BuildContext context) => CameraPreview(_controller);

  @override
  Future<void> dispose() async {
    await stop();
    await _controller.dispose();
  }
}

FrameData fromCameraImage(CameraImage image, int rotationDegrees) {
  final format = switch (image.format.group) {
    ImageFormatGroup.bgra8888 => FrameFormat.bgra8888,
    ImageFormatGroup.nv21 => FrameFormat.nv21,
    _ => FrameFormat.yuv420,
  };
  return FrameData(
    width: image.width,
    height: image.height,
    format: format,
    rotationDegrees: rotationDegrees,
    planes: [
      for (final p in image.planes)
        FramePlane(
          bytes: p.bytes,
          bytesPerRow: p.bytesPerRow,
          bytesPerPixel: p.bytesPerPixel,
        ),
    ],
  );
}
