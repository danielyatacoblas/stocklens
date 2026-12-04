import 'dart:typed_data';

import '../domain/entities/detection.dart';
import '../domain/entities/frame.dart';

/// Pixel normalization: value = (channel - mean) / std.
class Normalization {
  const Normalization(this.mean, this.std);

  /// [-1, 1], used by the MediaPipe EfficientDet-Lite float32 models.
  static const signedUnit = Normalization(127.5, 127.5);

  /// [0, 1].
  static const unit = Normalization(0, 255);

  final double mean;
  final double std;
}

/// Where the upright image landed inside the square model input, as
/// fractions of the input size.
class Letterbox {
  const Letterbox({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  static const identity = Letterbox(left: 0, top: 0, width: 1, height: 1);

  final double left;
  final double top;
  final double width;
  final double height;

  /// Maps a box from model-input space back to the upright image (0..1).
  BoundingBox toImage(BoundingBox b) => BoundingBox(
    (b.left - left) / width,
    (b.top - top) / height,
    (b.right - left) / width,
    (b.bottom - top) / height,
  ).clamp01();
}

class TensorInput {
  const TensorInput(this.tensor, this.letterbox);

  /// NHWC float32, [1, size, size, 3], RGB.
  final Float32List tensor;
  final Letterbox letterbox;
}

/// Converts a camera frame to a normalized square RGB tensor.
///
/// Rotates to upright, letterboxes to keep the aspect ratio (padding is
/// black) and samples with nearest neighbour, which is cheap enough in Dart
/// for a 320x320 input and runs inside the worker isolate.
TensorInput frameToTensor(
  FrameData frame, {
  required int size,
  Normalization norm = Normalization.signedUnit,
}) {
  final upW = frame.uprightWidth;
  final upH = frame.uprightHeight;
  final scale = size / upW < size / upH ? size / upW : size / upH;
  final newW = (upW * scale).round().clamp(1, size);
  final newH = (upH * scale).round().clamp(1, size);
  final padX = (size - newW) ~/ 2;
  final padY = (size - newH) ~/ 2;

  // Upright source coordinate for every output column / row (-1 = padding).
  final colSrc = Int32List(size);
  for (var ox = 0; ox < size; ox++) {
    final cx = ox - padX;
    colSrc[ox] = cx < 0 || cx >= newW
        ? -1
        : ((cx + 0.5) / scale).floor().clamp(0, upW - 1);
  }
  final rowSrc = Int32List(size);
  for (var oy = 0; oy < size; oy++) {
    final cy = oy - padY;
    rowSrc[oy] = cy < 0 || cy >= newH
        ? -1
        : ((cy + 0.5) / scale).floor().clamp(0, upH - 1);
  }

  final out = Float32List(size * size * 3);
  final padValue = (0 - norm.mean) / norm.std;
  final invStd = 1.0 / norm.std;
  final mean = norm.mean;
  final reader = _PixelReader(frame);
  final rgb = Int32List(3);
  final rot = ((frame.rotationDegrees % 360) + 360) % 360;
  final sw = frame.width;
  final sh = frame.height;

  var o = 0;
  for (var oy = 0; oy < size; oy++) {
    final uy = rowSrc[oy];
    for (var ox = 0; ox < size; ox++) {
      final ux = colSrc[ox];
      if (uy < 0 || ux < 0) {
        out[o++] = padValue;
        out[o++] = padValue;
        out[o++] = padValue;
        continue;
      }
      // Upright (ux, uy) -> sensor (sx, sy) for a clockwise display rotation.
      final int sx;
      final int sy;
      switch (rot) {
        case 90:
          sx = uy;
          sy = sh - 1 - ux;
        case 180:
          sx = sw - 1 - ux;
          sy = sh - 1 - uy;
        case 270:
          sx = sw - 1 - uy;
          sy = ux;
        default:
          sx = ux;
          sy = uy;
      }
      reader.read(sx, sy, rgb);
      out[o++] = (rgb[0] - mean) * invStd;
      out[o++] = (rgb[1] - mean) * invStd;
      out[o++] = (rgb[2] - mean) * invStd;
    }
  }

  return TensorInput(
    out,
    Letterbox(
      left: padX / size,
      top: padY / size,
      width: newW / size,
      height: newH / size,
    ),
  );
}

class _PixelReader {
  _PixelReader(this.frame);

  final FrameData frame;

  void read(int x, int y, Int32List rgb) {
    final p = frame.planes;
    switch (frame.format) {
      case FrameFormat.rgb888:
        final i = y * p[0].bytesPerRow + x * 3;
        rgb[0] = p[0].bytes[i];
        rgb[1] = p[0].bytes[i + 1];
        rgb[2] = p[0].bytes[i + 2];
      case FrameFormat.bgra8888:
        final i = y * p[0].bytesPerRow + x * 4;
        rgb[0] = p[0].bytes[i + 2];
        rgb[1] = p[0].bytes[i + 1];
        rgb[2] = p[0].bytes[i];
      case FrameFormat.yuv420:
        final yv = p[0].bytes[y * p[0].bytesPerRow + x];
        final int u;
        final int v;
        if (p.length >= 3) {
          final uStride = p[1].bytesPerPixel ?? 1;
          final vStride = p[2].bytesPerPixel ?? 1;
          u = p[1].bytes[(y >> 1) * p[1].bytesPerRow + (x >> 1) * uStride];
          v = p[2].bytes[(y >> 1) * p[2].bytesPerRow + (x >> 1) * vStride];
        } else {
          // iOS 420 bi-planar: plane 1 holds interleaved U/V.
          final i = (y >> 1) * p[1].bytesPerRow + (x >> 1) * 2;
          u = p[1].bytes[i];
          v = p[1].bytes[i + 1];
        }
        _yuvToRgb(yv, u, v, rgb);
      case FrameFormat.nv21:
        final bpr = p[0].bytesPerRow;
        final yv = p[0].bytes[y * bpr + x];
        final uvStart = bpr * frame.height;
        final i = uvStart + (y >> 1) * bpr + (x >> 1) * 2;
        _yuvToRgb(yv, p[0].bytes[i + 1], p[0].bytes[i], rgb);
    }
  }

  /// BT.601 full-range conversion, as produced by Android camera YUV.
  static void _yuvToRgb(int y, int u, int v, Int32List rgb) {
    final du = u - 128;
    final dv = v - 128;
    rgb[0] = (y + 1.402 * dv).round().clamp(0, 255);
    rgb[1] = (y - 0.344136 * du - 0.714136 * dv).round().clamp(0, 255);
    rgb[2] = (y + 1.772 * du).round().clamp(0, 255);
  }
}
