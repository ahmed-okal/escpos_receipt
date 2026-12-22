// Renders the sample receipt as HTML so it can be screenshotted.
//
// The preview draws the lines the builder hands the printer, in the order the
// printer receives them, at the proportions of 80 mm paper. It is a drawing,
// not a printer: a thermal printer gives every glyph one fixed-width column,
// and a browser font does not, so the columns are approximate.
//
//   dart run tool/preview.dart > receipt.html
//   google-chrome --headless --screenshot=doc/receipt.png --window-size=520,1150 file:///abs/receipt.html
import 'dart:convert';

import 'package:escpos_receipt/escpos_receipt.dart';

import '../example/receipt.dart';

void main() {
  final receipt = sampleReceipt();
  final body = receipt.logicalLines.map((line) {
    if (line.isEmpty) return '&nbsp;';
    if (line == ReceiptBuilder.qrPlaceholder) {
      return '<span class="qr">QR</span>';
    }
    return _escape(line);
  }).join('\n');

  print('''
<!doctype html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<title>Receipt preview</title>
<style>
  body { background: #e9e7e2; margin: 0; padding: 36px; display: flex; justify-content: center; }
  .paper {
    width: 420px; background: #fff; padding: 20px 22px 64px;
    box-shadow: 0 6px 24px rgba(0,0,0,.18);
    font-family: "Noto Naskh Arabic", "DejaVu Sans Mono", monospace;
    font-size: 14px; line-height: 1.65; color: #111;
    white-space: pre; direction: rtl; unicode-bidi: plaintext;
  }
  .qr { display: inline-block; width: 92px; height: 92px; border: 2px dashed #bbb;
    border-radius: 4px; font-size: 11px; color: #aaa; text-align: center;
    line-height: 92px; letter-spacing: .1em; }
</style>
</head>
<body>
  <div class="paper">$body</div>
</body>
</html>''');
}

String _escape(String text) => const HtmlEscape().convert(text);
