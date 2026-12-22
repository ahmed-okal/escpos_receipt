import 'package:escpos_receipt/escpos_receipt.dart';
import 'package:test/test.dart';

void main() {
  group('encode', () {
    test('CP437 keeps ASCII where it is', () {
      expect(encode('A', CodePage.cp437), [0x41]);
      expect(encode('5', CodePage.cp437), [0x35]);
    });

    test('CP1256 maps the base Arabic letters', () {
      expect(encode('س', CodePage.cp1256), [0xD3]);
      expect(encode('ا', CodePage.cp1256), [0xC7]);
    });

    test('CP864 maps the presentation forms it has', () {
      // Seen initial form and the final lam-alef ligature.
      expect(encode(String.fromCharCodes([0xFEB3]), CodePage.cp864), [0xD3]);
      expect(encode(String.fromCharCodes([0xFEFC]), CodePage.cp864), [0x9E]);
    });

    test('falls back to the base letter when a form is missing', () {
      // Meem final (U+FEE0) is not in CP864; the base meem (U+0645) is not
      // either, so the next fallback is the '?'.
      expect(encode(String.fromCharCodes([0xFEE0]), CodePage.cp864), [0x3F]);

      // In CP1256 the final meem has no entry but the base letter does.
      expect(encode(String.fromCharCodes([0xFEE0]), CodePage.cp1256), [0xE1]);
    });

    test('reports the characters it could not encode', () {
      final missing = <int>[];
      final bytes = encode(
        '€',
        CodePage.cp864,
        onUnmappable: missing.add,
      );
      expect(bytes, [0x3F]);
      expect(missing, [0x20AC]);
    });

    test('reports coverage per code page', () {
      expect(CodePage.cp864.covers(0xFEB3), isTrue);
      expect(CodePage.cp864.covers(0xFEE0), isFalse);
      expect(CodePage.cp1256.covers(0x0633), isTrue);
    });
  });
}
