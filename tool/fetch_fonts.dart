// Downloads Manrope into assets/fonts/ so the app never fetches fonts at
// runtime (google_fonts finds bundled "Manrope-<Weight>.ttf" assets first).
//
//   dart run tool/fetch_fonts.dart
//
// Source: the static files google_fonts 9.0.0 itself would download
// (https://fonts.gstatic.com/s/a/<sha256>.ttf); hashes and sizes copied from
// google_fonts-9.0.0/lib/src/google_fonts_parts/part_m.dart.
// License: SIL Open Font License 1.1 (OFL.txt from github.com/google/fonts,
// ofl/manrope). Approved by Daniel on 2026-12-03.

import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

const fonts = {
  'ExtraLight': (
    'cf40c4c0abb2d5f04e0128d022f23216f2fc4d8094f928214fddb01f9810585f',
    94848,
  ),
  'Light': (
    '7f3d91d5b90f10d26b82559d7bdd4f5acab7be00fc87f5279106687e45a08cfa',
    94856,
  ),
  'Regular': (
    'be2c40a58fbf6c664a5103f086beaad13008d72dc642b82cc214feaaac3b4512',
    94948,
  ),
  'Medium': (
    'f85a9b09c9449d2093b67354ac5894890891fa31daf02c470f0d4206b1e03f2d',
    95036,
  ),
  'SemiBold': (
    '126493d07336a0628d130d7a865098475284fa94364fc4ae76fb689278bbbd93',
    95072,
  ),
  'Bold': (
    'f5e0482988eb686e8fa2f6bcf586f627ff39c1e9305adc90ae07edc4130ab378',
    94904,
  ),
  'ExtraBold': (
    '574157e96dcb3b1dd593f4fd26d62a752b395f6ab94984d1a23ed7570e5391ee',
    95664,
  ),
};

const licenseUrl =
    'https://raw.githubusercontent.com/google/fonts/main/ofl/manrope/OFL.txt';

Future<void> main() async {
  final dir = Directory(
    '${File.fromUri(Platform.script).parent.parent.path}/assets/fonts',
  );
  await dir.create(recursive: true);
  final client = HttpClient()..userAgent = 'stocklens-fetch-fonts';
  try {
    for (final e in fonts.entries) {
      final (hash, size) = e.value;
      final out = File('${dir.path}/Manrope-${e.key}.ttf');
      if (out.existsSync() &&
          sha256.convert(out.readAsBytesSync()).toString() == hash) {
        stdout.writeln('ok (cached) ${out.path}');
        continue;
      }
      final bytes = await _get(
        client,
        'https://fonts.gstatic.com/s/a/$hash.ttf',
      );
      final got = sha256.convert(bytes).toString();
      if (bytes.length != size || got != hash) {
        throw StateError(
          'Checksum mismatch for Manrope-${e.key}: $got (${bytes.length} B)',
        );
      }
      await out.writeAsBytes(bytes);
      stdout.writeln('ok ${out.path}');
    }
    final license = await _get(client, licenseUrl);
    await File('${dir.path}/OFL.txt').writeAsBytes(license);
    stdout.writeln('ok ${dir.path}/OFL.txt (${license.length} B)');
  } finally {
    client.close();
  }
}

Future<List<int>> _get(HttpClient client, String url) async {
  final res = await (await client.getUrl(Uri.parse(url))).close();
  if (res.statusCode != 200) {
    throw HttpException('HTTP ${res.statusCode} for $url');
  }
  final b = BytesBuilder();
  await for (final chunk in res) {
    b.add(chunk);
  }
  return b.takeBytes();
}
