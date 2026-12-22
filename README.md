# escpos_receipt

[![CI](https://github.com/ahmed-okal/escpos_receipt/actions/workflows/ci.yml/badge.svg)](https://github.com/ahmed-okal/escpos_receipt/actions/workflows/ci.yml)

Build thermal-printer receipts in Dart, in Arabic and in English, and print them
to one printer or to every printer on the shop network.

Thermal printers print bytes as glyphs, with no font engine and no text
shaping. Arabic has to be written as *presentation forms* before it is encoded,
and a line that mixes Arabic with prices has to be reordered for a printer that
only prints left to right. This package does both, encodes the result in the
code page the printer expects, and reports what it could not encode instead of
printing a wrong number.

```dart
import 'package:escpos_receipt/escpos_receipt.dart';

final receipt = ReceiptBuilder(paper: PaperWidth.mm80)
  ..centre('كافيه النخيل', bold: true, heightScale: 2)
  ..centre('CAFE EL NAKHEEL')
  ..divider()
  ..row('لاتيه', '25.00')
  ..row('كرواسون', '18.00')
  ..divider()
  ..row('الإجمالي', '43.00', bold: true)
  ..feed(2)
  ..cut();

final printers = MultiPrinter()
  ..add('till', TcpPrinter('192.168.1.51'))
  ..add('kitchen', TcpPrinter('192.168.1.52'));

final report = await printers.printAll(receipt.build());
if (!report.allOk) {
  print('not printed on ${report.failures.map((f) => f.name).join(', ')}');
}
```

## What it does

- **Arabic shaping.** `ArabicShaper.shape` turns base letters into the
  presentation forms the printer can print, using the joining rules taken from
  the Unicode character database: a letter joins forward when it has an initial
  form, backward when it has a final form. Lam-alef becomes one glyph.
- **Bidi for one line.** `Bidi.toVisual` reorders a receipt line so a price ends
  up on the left of an Arabic label. It is not the full Unicode bidi algorithm;
  it covers what a receipt contains, and the README says so.
- **Code pages.** CP437, CP1256 and CP864, with a fallback from a shaped form to
  its base letter when the page has no glyph for the form, and `?` plus a report
  when it has neither.
- **Layout.** Alignment, double width and height, two-column rows that fill the
  paper width, dividers, QR, Code 128, feed, cut and cash-drawer pulse.
- **Several printers.** `MultiPrinter` sends one job to every registered printer
  in parallel, retries each one, and returns a per-printer report. One printer
  being switched off does not lose the others' copies.

## Which code page, and why it matters

| Code page | Contains | Use with | Note |
| --- | --- | --- | --- |
| CP437 | Latin | anything | Western receipts only |
| CP1256 | base Arabic letters | `ArabicMode.raw` | the printer's firmware does the shaping |
| CP864 | Arabic presentation forms | `ArabicMode.shaped` | the table has every isolated form but only some joined ones |

No code page is complete, so the package never silently drops a character:

```dart
final builder = ReceiptBuilder(codePage: CodePage.cp864);
builder.line('فاتورة');
if (builder.unmappableRunes.isNotEmpty) {
  // log it: these printed as '?'
}
```

`CodePage.covers(rune)` answers the same question before you print.

## Screenshots

`tool/preview.dart` renders the sample receipt from `example/receipt.dart` as
HTML, which is how `doc/receipt.png` was produced:

```bash
dart run tool/preview.dart > /tmp/receipt.html
```

![Receipt preview](doc/receipt.png)

## Tests

```bash
dart pub get
dart analyze
dart test
```

The tests cover shaping (initial, medial, final and isolated forms, lam-alef,
vowel marks, right-joining letters), bidi ordering, the code page tables, the
byte stream a builder produces, and the multi-printer dispatch with a fake
transport. No printer and no network are needed.

## Layout

```
lib/escpos_receipt.dart      the public surface
lib/src/arabic.dart          shaping and bidi
lib/src/encoder.dart         code pages and encoding
lib/src/builder.dart         the receipt builder
lib/src/commands.dart        ESC/POS command bytes
lib/src/transport.dart       TCP transport and multi-printer dispatch
lib/src/tables.dart          generated: Unicode forms and code page tables
tool/generate_tables.py      regenerates tables.dart
tool/preview.dart            renders the sample receipt as HTML
example/receipt.dart         the sample receipt used above
```

`tables.dart` is generated from the Unicode character database and the Unicode
Consortium code page mappings, so it is not hand-maintained.

## Licence

MIT.
