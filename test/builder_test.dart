import 'package:escpos_receipt/escpos_receipt.dart';
import 'package:test/test.dart';

void main() {
  group('ReceiptBuilder', () {
    test('starts with the initialise command', () {
      final bytes = (ReceiptBuilder()..line('hi')).build();
      expect(bytes.take(2), [0x1B, 0x40]);
    });

    test('selects the code page when it is given an index', () {
      final bytes = ReceiptBuilder(codePageIndex: 22).build();
      expect(bytes.sublist(0, 5), [0x1B, 0x40, 0x1B, 0x74, 22]);
    });

    test('a divider fills the paper width', () {
      final builder = ReceiptBuilder(paper: PaperWidth.mm58)..divider();
      final body = builder.body;
      expect(body.where((b) => b == 0x2D).length, 32);
    });

    test('a row is exactly one paper width wide', () {
      final builder = ReceiptBuilder(paper: PaperWidth.mm80)
        ..row('لاتيه', '25.00');
      // The line starts after the alignment command.
      final line = builder.body.sublist(3, builder.body.length - 1);
      // The last byte is the line feed.
      expect(builder.body.last, 0x0A);
      // Every byte in the line is a single-column character in CP864.
      expect(line.length, 48);
    });

    test('a row reads label first and prints the price on the left', () {
      final builder = ReceiptBuilder(
        paper: PaperWidth.mm58,
        codePage: CodePage.cp1256,
        arabicMode: ArabicMode.raw,
      )..row('كافيه', '25');

      // Written in reading order: the label, then the price.
      final logical = builder.logicalLines.single;
      expect(logical.startsWith('كافيه'), isTrue);
      expect(logical.trimRight().endsWith('25'), isTrue);

      // Printed for a left-to-right printer: the price comes out first.
      final printed = String.fromCharCodes(
        builder.body.sublist(3, builder.body.length - 1),
      );
      expect(printed.startsWith('25'), isTrue);
    });

    test('a row keeps at least one space when the text is too long', () {
      final builder = ReceiptBuilder(paper: PaperWidth.mm58, columns: 10)
        ..row('abcdefghij', '123456789');
      final text = String.fromCharCodes(
        builder.body.sublist(3, builder.body.length - 1),
      );
      expect(text.length <= 10, isTrue);
      expect(text.contains(' '), isTrue);
    });

    test('bold wraps the line and turns itself off', () {
      final builder = ReceiptBuilder()..line('total', bold: true);
      final body = builder.body;
      expect(body.take(3), [0x1B, 0x45, 1]);
      expect(body.sublist(body.length - 4), [0x0A, 0x1B, 0x45, 0]);
    });

    test('centre uses the centre alignment command', () {
      final builder = ReceiptBuilder()..centre('header');
      expect(builder.body.take(3), [0x1B, 0x61, 1]);
    });

    test('cut emits the cut command', () {
      final builder = ReceiptBuilder()..cut();
      expect(builder.body, [0x1D, 0x56, 0]);
    });

    test('records characters the code page cannot print', () {
      final builder = ReceiptBuilder()..line('€');
      expect(builder.unmappableRunes, [0x20AC]);
    });

    test('raw bytes are appended as they are', () {
      final builder = ReceiptBuilder()..raw([0x1B, 0x70, 0x00, 0x78, 0xF0]);
      expect(builder.body, [0x1B, 0x70, 0x00, 0x78, 0xF0]);
    });

    test('shapes Arabic when it is in shaped mode', () {
      final builder = ReceiptBuilder(
        codePage: CodePage.cp1256,
        arabicMode: ArabicMode.shaped,
      )..line('سلام');
      // The line the printer gets is the shaped text, encoded in CP1256.
      // Shaped, then reordered for the printer: the visual order is reversed.
      final shaped = String.fromCharCodes([0xFEE1, 0xFEFC, 0xFEB3]);
      expect(
        builder.body,
        [0x1B, 0x61, 0x00, ...encode(shaped, CodePage.cp1256), 0x0A],
      );
    });
  });
}
