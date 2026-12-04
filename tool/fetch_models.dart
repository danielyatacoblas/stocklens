// Downloads the detection model into assets/models/ and verifies it.
//
//   dart run tool/fetch_models.dart          # shows what would be downloaded
//   dart run tool/fetch_models.dart --yes    # downloads and verifies SHA-256
//
// Model: MediaPipe EfficientDet-Lite0, float32 (CompiledModel needs float32).
// Source: Google's litert-community repository on Hugging Face, linked from
// https://developers.google.com/edge/mediapipe/solutions/vision/object_detector
// The same file (same size) is served from Google Cloud Storage:
// https://storage.googleapis.com/mediapipe-models/object_detector/efficientdet_lite0/float32/latest/efficientdet_lite0.tflite
// License: Apache-2.0 (model card front matter, checked 2026-12-03).
// Ultralytics / YOLO weights are deliberately NOT used (AGPL-3.0).

import 'dart:io';

import 'package:crypto/crypto.dart';

const _repo =
    'https://huggingface.co/litert-community/MediaPipe-ObjectDetector-EfficientDet-Lite0';

class ModelFile {
  const ModelFile(this.url, this.target, this.bytes, this.sha256);

  final String url;
  final String target;
  final int bytes;
  final String sha256;
}

const files = [
  ModelFile(
    '$_repo/resolve/main/efficientdet_lite0_float32.tflite',
    'assets/models/efficientdet_lite0.tflite',
    13836895,
    '40338edf5ec70d43e318b0a716a84d4564cd1802759a7a07170c7e43796dbf58',
  ),
  ModelFile(
    '$_repo/resolve/main/labelmap.txt',
    'assets/models/labelmap.txt',
    661,
    'f8803ef7900160c629d570848dfda4175e21667bf7b71f73f8ece4938c9f2bf2',
  ),
];

Future<void> main(List<String> args) async {
  final root = File.fromUri(Platform.script).parent.parent;
  stdout.writeln(
    'Model: MediaPipe EfficientDet-Lite0 float32 - license Apache-2.0',
  );
  stdout.writeln('Card:  $_repo');
  for (final f in files) {
    stdout.writeln(
      '  ${f.url}\n    -> ${f.target} (${f.bytes} bytes, sha256 ${f.sha256.substring(0, 12)}...)',
    );
  }
  if (!args.contains('--yes')) {
    stdout.writeln(
      '\nNothing downloaded. Re-run with --yes to fetch these files.',
    );
    return;
  }

  final client = HttpClient()..userAgent = 'stocklens-bench-fetch';
  try {
    for (final f in files) {
      final out = File('${root.path}/${f.target}');
      if (out.existsSync() && _sha256(out) == f.sha256) {
        stdout.writeln('ok (cached) ${f.target}');
        continue;
      }
      stdout.writeln('downloading ${f.target} ...');
      final req = await client.getUrl(Uri.parse(f.url));
      final res = await req.close();
      if (res.statusCode != 200) {
        throw HttpException('HTTP ${res.statusCode} for ${f.url}');
      }
      final tmp = File('${out.path}.part');
      await tmp.parent.create(recursive: true);
      await res.pipe(tmp.openWrite());
      final hash = _sha256(tmp);
      if (tmp.lengthSync() != f.bytes || hash != f.sha256) {
        tmp.deleteSync();
        throw StateError(
          'Checksum mismatch for ${f.target}: got $hash, expected ${f.sha256}',
        );
      }
      tmp.renameSync(out.path);
      stdout.writeln('ok ${f.target}');
    }
  } finally {
    client.close();
  }
  stdout.writeln(
    '\nDone. Rebuild the app: the real model replaces the demo engine.',
  );
}

String _sha256(File f) => sha256.convert(f.readAsBytesSync()).toString();
