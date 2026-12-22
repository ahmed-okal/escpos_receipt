// Renders the sample receipt as HTML so it can be screenshotted.
//
// The preview shows the same lines the builder sends, in the order the printer
// receives them, with the shape of 80 mm paper. Run it with:
//
//   dart run tool/preview.dart > receipt.html
import 'dart:convert';

import 'package:escpos_receipt/escpos_receipt.dart';

import '../example/receipt.dart';

/// Splits the byte stream into the lines the printer will print.
List<String> linesOf(List<int> bytes, CodePage page) {
  final lines = <String>[];
  var current = <int>[];
  var i = 0;
  while (i < bytes.length) {
    final byte = bytes[i];
    // ESC @ and ESC t n are preamble, skip them.
    if (byte == 0x1B && i + 1 < bytes.length && bytes[i + 1] == 0x40) {
      i += 2;
      continue;
    }
    if (byte == 0x1B && i + 1 < bytes.length && bytes[i + 1] == 0x74) {
      i += 3;
      continue;
    }
    // Alignment, bold, underline and size commands print nothing.
    if (byte == 0x1B && i + 1 < bytes.length) {
      final command = bytes[i + 1];
      if (command == 0x61 || command == 0x45 || command == 0x2D || command == 0x64) {
        i += 3;
        continue;
      }
    }
    if (byte == 0x1D && i + 1 < bytes.length) {
      final command = bytes[i + 1];
      if (command == 0x21) {
        i += 3;
        continue;
      }
      if (command == 0x28) {
        // GS ( k ... a QR block, skip its length.
        final length = (bytes[i + 3] << 8) | bytes[i + 4];
        i += 5 + length;
        continue;
      }
      if (command == 0x56) {
        i += 3;
        continue;
      }
    }
    if (byte == 0x0A) {
      lines.add(_decode(current, page));
      current = <int>[];
      i++;
      continue;
    }
    current.add(byte);
    i++;
  }
  if (current.isNotEmpty) lines.add(_decode(current, page));
  return lines;
}

String _decode(List<int> bytes, CodePage page) {
  final runes = <int>[];
  for (final byte in bytes) {
    final rune = page.runeFor(byte);
    runes.add(rune ?? 0x3F);
  }
  return String.fromCharCodes(runes);
}

void main() {
  const page = CodePage.cp1256;
  final lines = linesOf(sampleReceipt().build(), page);
  final body = lines.map((line) => line.isEmpty ? '&nbsp;' : _escape(line)).join('\n');
  print('''
<!doctype html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<title>Receipt preview</title>
<style>
  body { background: #e9e7e2; margin: 0; padding: 40px; display: flex; justify-content: center; }
  .paper {
    width: 384px; background: #fff; padding: 22px 18px 60px;
    box-shadow: 0 6px 24px rgba(0,0,0,.18); font-family: "DejaVu Sans Mono", monospace;
    font-size: 13px; line-height: 1.5; color: #111; white-space: pre; direction: rtl; unicode-bidi: plaintext;
  }
  .tear { height: 10px; background:
    linear-gradient(135deg, #e9e7e2 6px, transparent 0) 0 0,
    linear-gradient(225deg, #e9e7e2 6px, transparent 0) 0 0;
    background-size: 12px 12px; background-repeat: repeat-x; }
</style>
</head>
<body>
  <div class="paper">$body</div>
</body>
</html>''');
}

String _escape(String text) => const HtmlEscape().convert(text);
