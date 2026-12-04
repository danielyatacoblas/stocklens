// Writes docs/qr-download.svg: a QR code for the direct APK download link.
//   dart run tool/make_qr.dart [url]
import 'dart:io';

import 'package:qr/qr.dart';

const defaultUrl =
    'https://github.com/danielyatacoblas/stocklens/releases/latest/download/stocklens-arm64-v8a.apk';

void main(List<String> args) {
  final url = args.isEmpty ? defaultUrl : args.first;
  final image = QrImage(
    QrCode(
      payload: QrPayload.fromString(url),
      errorCorrectLevel: QrErrorCorrectLevel.medium,
    ),
  );
  const cell = 8;
  const quiet = 4;
  final n = image.moduleCount;
  final size = (n + quiet * 2) * cell;
  final b = StringBuffer()
    ..writeln(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $size $size" '
      'width="220" height="220" shape-rendering="crispEdges">',
    )
    ..writeln('<rect width="$size" height="$size" fill="#ffffff"/>')
    ..write('<path fill="#13212B" d="');
  for (var r = 0; r < n; r++) {
    for (var c = 0; c < n; c++) {
      if (image.isDark(r, c)) {
        b.write(
          'M${(c + quiet) * cell} ${(r + quiet) * cell}h${cell}v${cell}h-${cell}z',
        );
      }
    }
  }
  b.writeln('"/>\n</svg>');
  File('docs/qr-download.svg')
    ..createSync(recursive: true)
    ..writeAsStringSync(b.toString());
  stdout.writeln('wrote docs/qr-download.svg for $url');
}
