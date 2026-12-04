import 'dart:typed_data';

/// Pixel layout of a camera frame.
enum FrameFormat {
  /// Three planes Y, U, V (Android YUV_420_888 and iOS 420 bi-planar mapped
  /// to 2-3 planes). Chroma is subsampled 2x2.
  yuv420,

  /// One plane: Y followed by interleaved V/U (Android NV21).
  nv21,

  /// One plane, 4 bytes per pixel B, G, R, A (iOS).
  bgra8888,

  /// One plane, 3 bytes per pixel R, G, B. Used by synthetic sources and tests.
  rgb888,
}

class FramePlane {
  const FramePlane({
    required this.bytes,
    required this.bytesPerRow,
    this.bytesPerPixel,
  });

  final Uint8List bytes;
  final int bytesPerRow;

  /// Pixel stride. For Android chroma planes 1 (planar) or 2 (semi-planar).
  final int? bytesPerPixel;
}

/// A camera frame copied out of the camera plugin so it can cross isolates.
class FrameData {
  const FrameData({
    required this.width,
    required this.height,
    required this.format,
    required this.planes,
    this.rotationDegrees = 0,
  });

  /// Size in sensor orientation (before [rotationDegrees] is applied).
  final int width;
  final int height;
  final FrameFormat format;
  final List<FramePlane> planes;

  /// Clockwise rotation needed to show the frame upright: 0, 90, 180 or 270.
  final int rotationDegrees;

  bool get isRotatedSideways => rotationDegrees % 180 != 0;

  int get uprightWidth => isRotatedSideways ? height : width;
  int get uprightHeight => isRotatedSideways ? width : height;

  /// Builds an RGB frame from a pixel callback. Handy for tests and the
  /// synthetic benchmark source.
  factory FrameData.rgb(
    int width,
    int height,
    (int r, int g, int b) Function(int x, int y) pixel, {
    int rotationDegrees = 0,
  }) {
    final bytes = Uint8List(width * height * 3);
    var i = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final (r, g, b) = pixel(x, y);
        bytes[i++] = r;
        bytes[i++] = g;
        bytes[i++] = b;
      }
    }
    return FrameData(
      width: width,
      height: height,
      format: FrameFormat.rgb888,
      planes: [
        FramePlane(bytes: bytes, bytesPerRow: width * 3, bytesPerPixel: 3),
      ],
      rotationDegrees: rotationDegrees,
    );
  }
}
