import 'package:escpos_receipt/escpos_receipt.dart';
import 'package:test/test.dart';

String cps(List<int> runes) => String.fromCharCodes(runes);

void main() {
  group('ArabicShaper', () {
    test('shapes a word into initial, ligature and final forms', () {
      // س initial, lam+alef final ligature, م final.
      expect(
        ArabicShaper.shape('سلام'),
        cps([0xFEB3, 0xFEFC, 0xFEE1]),
      );
    });

    test('shapes four joining letters through every form', () {
      // م initial, ح medial, م medial, د final.
      expect(
        ArabicShaper.shape('محمد'),
        cps([0xFEE3, 0xFEA4, 0xFEE4, 0xFEAA]),
      );
    });

    test('leaves right-joining letters isolated', () {
      // د and ا and ر cannot join to the letter after them.
      expect(
        ArabicShaper.shape('دار'),
        cps([0xFEA9, 0xFE8D, 0xFEAD]),
      );
    });

    test('uses the isolated lam-alef ligature at the start of a word', () {
      expect(ArabicShaper.shape('لا'), cps([0xFEFB]));
    });

    test('uses the final lam-alef ligature after a joining letter', () {
      // ب initial, then lam+alef final.
      expect(ArabicShaper.shape('بلا'), cps([0xFE91, 0xFEFC]));
    });

    test('keeps vowel marks without breaking the join', () {
      expect(
        ArabicShaper.shape('مَحَمَّد'),
        cps([0xFEE3, 0x064E, 0xFEA4, 0x064E, 0xFEE4, 0x064E, 0x0651, 0xFEAA]),
      );
    });

    test('passes Latin text, digits and punctuation through untouched', () {
      expect(ArabicShaper.shape('Latte 25.00 EGP'), 'Latte 25.00 EGP');
      expect(ArabicShaper.shape('كافيه (2)').length, 'كافيه (2)'.length);
    });

    test('is idempotent for text that is already shaped', () {
      final shaped = ArabicShaper.shape('سلام');
      expect(ArabicShaper.shape(shaped), shaped);
    });
  });

  group('Bidi', () {
    test('detects the paragraph direction', () {
      expect(Bidi.isRtl('كافيه'), isTrue);
      expect(Bidi.isRtl('Latte'), isFalse);
      expect(Bidi.isRtl('25.00'), isFalse);
    });

    test('puts the number on the left of an Arabic line', () {
      expect(Bidi.toVisual('كافيه 25'), '25 هيفاك');
    });

    test('reverses an Arabic word inside a Latin line', () {
      expect(Bidi.toVisual('Latte 25 ج.م'), 'Latte 25 م.ج');
    });

    test('reverses the run order around brackets', () {
      expect(Bidi.toVisual('(كافيه)'), ')هيفاك(');
    });

    test('leaves a Latin line alone', () {
      expect(Bidi.toVisual('Latte 25.00'), 'Latte 25.00');
    });
  });
}
