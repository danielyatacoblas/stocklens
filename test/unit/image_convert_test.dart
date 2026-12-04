import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:stocklens_bench/domain/entities/detection.dart';
import 'package:stocklens_bench/domain/entities/frame.dart';
import 'package:stocklens_bench/workers/image_convert.dart';

/// Reads pixel (x, y) of an NHWC tensor back to 0..255 with [Normalization.unit].
List<int> px(Float32List t, int size, int x, int y) {
  final i = (y * size + x) * 3;
  return [for (var c = 0; c < 3; c++) (t[i + c] * 255).round()];
}

void main() {
  // 2x2 image: red, green / blue, white.
  final quad = FrameData.rgb(
    2,
    2,
    (x, y) => switch ((x, y)) {
      (0, 0) => (255, 0, 0),
      (1, 0) => (0, 255, 0),
      (0, 1) => (0, 0, 255),
      _ => (255, 255, 255),
    },
  );

  test('square RGB at same size is copied as-is', () {
    final r = frameToTensor(quad, size: 2, norm: Normalization.unit);
    expect(r.tensor.length, 2 * 2 * 3);
    expect(px(r.tensor, 2, 0, 0), [255, 0, 0]);
    expect(px(r.tensor, 2, 1, 0), [0, 255, 0]);
    expect(px(r.tensor, 2, 0, 1), [0, 0, 255]);
    expect(px(r.tensor, 2, 1, 1), [255, 255, 255]);
    expect(r.letterbox.left, 0);
    expect(r.letterbox.width, 1);
  });

  test('signed normalization maps 0..255 to -1..1', () {
    final r = frameToTensor(quad, size: 2);
    expect(r.tensor[0], closeTo(1, 1e-6)); // R of red
    expect(r.tensor[1], closeTo(-1, 1e-6)); // G of red
  });

  test('upscale with nearest neighbour', () {
    final r = frameToTensor(quad, size: 4, norm: Normalization.unit);
    expect(px(r.tensor, 4, 0, 0), [255, 0, 0]);
    expect(px(r.tensor, 4, 1, 1), [255, 0, 0]);
    expect(px(r.tensor, 4, 3, 0), [0, 255, 0]);
    expect(px(r.tensor, 4, 3, 3), [255, 255, 255]);
  });

  test('wide image is letterboxed top and bottom with black', () {
    final wide = FrameData.rgb(4, 2, (x, y) => (200, 200, 200));
    final r = frameToTensor(wide, size: 4, norm: Normalization.unit);
    expect(r.letterbox.top, closeTo(0.25, 1e-9));
    expect(r.letterbox.height, closeTo(0.5, 1e-9));
    expect(px(r.tensor, 4, 0, 0), [0, 0, 0]); // padding row
    expect(px(r.tensor, 4, 0, 1), [200, 200, 200]); // content row
    expect(px(r.tensor, 4, 3, 3), [0, 0, 0]);
  });

  test('rotation 90 turns the sensor image clockwise', () {
    // Sensor 2x1: left red, right green. Rotated 90 cw -> 1x2 upright:
    // top red, bottom green.
    final sensor = FrameData.rgb(
      2,
      1,
      (x, y) => x == 0 ? (255, 0, 0) : (0, 255, 0),
      rotationDegrees: 90,
    );
    expect(sensor.uprightWidth, 1);
    expect(sensor.uprightHeight, 2);
    final r = frameToTensor(sensor, size: 2, norm: Normalization.unit);
    // Upright 1x2 letterboxed into 2x2: content column 0 (pad right half).
    expect(r.letterbox.width, closeTo(0.5, 1e-9));
    expect(px(r.tensor, 2, 0, 0), [255, 0, 0]);
    expect(px(r.tensor, 2, 0, 1), [0, 255, 0]);
  });

  test('rotation 180 and 270', () {
    final r180 = frameToTensor(
      FrameData.rgb(
        2,
        2,
        (x, y) => x == 0 && y == 0 ? (255, 0, 0) : (0, 0, 0),
        rotationDegrees: 180,
      ),
      size: 2,
      norm: Normalization.unit,
    );
    expect(px(r180.tensor, 2, 1, 1), [255, 0, 0]);

    // Sensor 2x1 left red; 270 cw (= 90 ccw) puts the left pixel at the bottom.
    final r270 = frameToTensor(
      FrameData.rgb(
        2,
        1,
        (x, y) => x == 0 ? (255, 0, 0) : (0, 255, 0),
        rotationDegrees: 270,
      ),
      size: 2,
      norm: Normalization.unit,
    );
    expect(px(r270.tensor, 2, 0, 0), [0, 255, 0]);
    expect(px(r270.tensor, 2, 0, 1), [255, 0, 0]);
  });

  test('BGRA channel order', () {
    final f = FrameData(
      width: 1,
      height: 1,
      format: FrameFormat.bgra8888,
      planes: [
        FramePlane(
          bytes: Uint8List.fromList([10, 20, 30, 255]),
          bytesPerRow: 4,
        ),
      ],
    );
    expect(
      px(frameToTensor(f, size: 1, norm: Normalization.unit).tensor, 1, 0, 0),
      [30, 20, 10],
    );
  });

  test('YUV420 3-plane: neutral chroma gives gray, V shifts to red', () {
    FrameData yuv(int y, int u, int v) => FrameData(
      width: 2,
      height: 2,
      format: FrameFormat.yuv420,
      planes: [
        FramePlane(
          bytes: Uint8List.fromList([y, y, y, y]),
          bytesPerRow: 2,
          bytesPerPixel: 1,
        ),
        FramePlane(
          bytes: Uint8List.fromList([u]),
          bytesPerRow: 1,
          bytesPerPixel: 1,
        ),
        FramePlane(
          bytes: Uint8List.fromList([v]),
          bytesPerRow: 1,
          bytesPerPixel: 1,
        ),
      ],
    );
    expect(
      px(
        frameToTensor(
          yuv(128, 128, 128),
          size: 1,
          norm: Normalization.unit,
        ).tensor,
        1,
        0,
        0,
      ),
      [128, 128, 128],
    );
    final red = px(
      frameToTensor(yuv(76, 85, 255), size: 1, norm: Normalization.unit).tensor,
      1,
      0,
      0,
    );
    expect(red[0], greaterThan(240));
    expect(red[1], lessThan(20));
    expect(red[2], lessThan(20));
  });

  test('YUV420 semi-planar chroma (pixel stride 2) as CameraX delivers it', () {
    // U plane bytes [U, V], V plane bytes [V, U]: interleaved buffer views.
    final f = FrameData(
      width: 2,
      height: 2,
      format: FrameFormat.yuv420,
      planes: [
        FramePlane(
          bytes: Uint8List.fromList([128, 128, 128, 128]),
          bytesPerRow: 2,
          bytesPerPixel: 1,
        ),
        FramePlane(
          bytes: Uint8List.fromList([128, 200]),
          bytesPerRow: 2,
          bytesPerPixel: 2,
        ),
        FramePlane(
          bytes: Uint8List.fromList([200, 128]),
          bytesPerRow: 2,
          bytesPerPixel: 2,
        ),
      ],
    );
    final p = px(
      frameToTensor(f, size: 1, norm: Normalization.unit).tensor,
      1,
      0,
      0,
    );
    expect(p[0], greaterThan(200)); // V=200 -> red boost
  });

  test('NV21 single plane: Y then interleaved V,U', () {
    final f = FrameData(
      width: 2,
      height: 2,
      format: FrameFormat.nv21,
      planes: [
        FramePlane(
          bytes: Uint8List.fromList([128, 128, 128, 128, 128, 128]),
          bytesPerRow: 2,
        ),
      ],
    );
    expect(
      px(frameToTensor(f, size: 1, norm: Normalization.unit).tensor, 1, 0, 0),
      [128, 128, 128],
    );
  });

  test('Letterbox.toImage undoes the padding', () {
    const lb = Letterbox(left: 0, top: 0.25, width: 1, height: 0.5);
    final b = lb.toImage(const BoundingBox(0.2, 0.25, 0.6, 0.5));
    expect(b.left, closeTo(0.2, 1e-9));
    expect(b.top, closeTo(0, 1e-9));
    expect(b.bottom, closeTo(0.5, 1e-9));
    // Boxes in the padding clamp to the image.
    expect(lb.toImage(const BoundingBox(0, 0, 1, 0.1)).height, 0);
  });
}
