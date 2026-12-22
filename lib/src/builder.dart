import 'arabic.dart';
import 'commands.dart';
import 'encoder.dart';

export 'encoder.dart' show CodePage;

/// Paper width, in the character columns a receipt printer prints.
enum PaperWidth {
  /// 58 mm paper, 32 columns at the standard font.
  mm58(32),

  /// 80 mm paper, 48 columns at the standard font.
  mm80(48);

  const PaperWidth(this.columns);

  /// Columns across the paper at the standard font size.
  final int columns;
}

/// Horizontal alignment.
enum Align { left, centre, right }

/// How Arabic is prepared before encoding.
enum ArabicMode {
  /// Convert to presentation forms and reorder the line.
  /// Use with [CodePage.cp864].
  shaped,

  /// Leave the letters alone. Use with [CodePage.cp1256] on firmware that
  /// shapes the text itself.
  raw,
}

/// Composes a receipt and turns it into the bytes a printer accepts.
///
/// ```dart
/// final receipt = ReceiptBuilder(paper: PaperWidth.mm80)
///   ..centre('كافيه النخيل', bold: true, heightScale: 2)
///   ..centre('CAFE EL NAKHEEL')
///   ..divider()
///   ..row('لاتيه', '25.00')
///   ..row('كرواسون', '18.00')
///   ..divider()
///   ..row('الإجمالي', '43.00', bold: true)
///   ..feed(2)
///   ..cut();
///
/// final bytes = receipt.build();
/// ```
class ReceiptBuilder {
  ReceiptBuilder({
    this.paper = PaperWidth.mm80,
    this.arabicMode = ArabicMode.shaped,
    this.codePage = CodePage.cp864,
    this.codePageIndex,
    this.columns,
  });

  /// Paper width, used for alignment and column layout.
  final PaperWidth paper;

  /// How Arabic text is prepared. See [ArabicMode].
  final ArabicMode arabicMode;

  /// The code page the printer is switched to.
  final CodePage codePage;

  /// The table number passed to `ESC t`. Printer specific: read the manual.
  /// When null no `ESC t` is sent and the printer keeps its current table.
  final int? codePageIndex;

  /// Overrides [PaperWidth.columns], for printers with a different font pitch.
  final int? columns;

  final List<int> _bytes = [];
  final List<int> _unmappable = [];
  final List<String> _rendered = [];

  /// The number of columns a line can hold.
  int get width => columns ?? paper.columns;

  /// Characters this receipt could not encode, in the order they were met.
  List<int> get unmappableRunes => List.unmodifiable(_unmappable);

  /// Shapes and reorders [text] for the printer.
  ///
  /// Shaping depends on [arabicMode]; the reordering does not, because a
  /// printer always prints the bytes left to right, whatever the firmware does
  /// about joining letters.
  String prepare(String text) {
    final shaped =
        arabicMode == ArabicMode.shaped ? ArabicShaper.shape(text) : text;
    return Bidi.toVisual(shaped);
  }

  /// Every line this receipt has written, as it was written: before shaping
  /// and before reordering.
  ///
  /// For previews and for tests that care about the layout rather than the
  /// bytes. A QR code appears as [qrPlaceholder].
  List<String> get logicalLines => List.unmodifiable(_rendered);

  /// What [renderedLines] shows where a QR code is printed.
  static const String qrPlaceholder = '[QR]';

  /// Writes one line, aligned.
  void line(
    String text, {
    Align align = Align.left,
    bool bold = false,
    bool underline = false,
    int widthScale = 1,
    int heightScale = 1,
  }) {
    final prepared = prepare(text);
    if (bold) _bytes.addAll(EscPos.bold(true));
    if (underline) _bytes.addAll(EscPos.underline(1));
    if (widthScale != 1 || heightScale != 1) {
      _bytes.addAll(EscPos.textSize(width: widthScale, height: heightScale));
    }
    _bytes.addAll(EscPos.align(_alignCode(align)));
    _bytes.addAll(_encode(prepared));
    _bytes.addAll(EscPos.lineFeed);
    _rendered.add(text);
    if (widthScale != 1 || heightScale != 1) _bytes.addAll(EscPos.textSize());
    if (underline) _bytes.addAll(EscPos.underline(0));
    if (bold) _bytes.addAll(EscPos.bold(false));
  }

  /// Writes one centred line.
  void centre(
    String text, {
    bool bold = false,
    bool underline = false,
    int widthScale = 1,
    int heightScale = 1,
  }) =>
      line(
        text,
        align: Align.centre,
        bold: bold,
        underline: underline,
        widthScale: widthScale,
        heightScale: heightScale,
      );

  /// Writes one right-aligned line.
  void right(String text, {bool bold = false}) =>
      line(text, align: Align.right, bold: bold);

  /// Writes a label and a value on one line, padded to the paper width.
  ///
  /// With [rtl] the value sits on the left and the label on the right, which is
  /// how Arabic receipts are printed: the eye reads the item on the right and
  /// follows the gap to the price on the left.
  void row(
    String label,
    String value, {
    bool rtl = true,
    bool bold = false,
    String filler = ' ',
  }) {
    // Widths are measured on the shaped text, because a lam-alef ligature is
    // one glyph on the paper; the row itself is written unshaped and shaped
    // once by [line].
    final labelLength = _shapedLength(label);
    final valueLength = _shapedLength(value);
    final gap = width - labelLength - valueLength;

    // The row is written in reading order: the label, then the gap, then the
    // value. Bidi puts the value on the left when the row reads right to left,
    // which is what the printer needs.
    final String text;
    if (gap < 1) {
      final room = width - valueLength - 1;
      final trimmed = _truncate(label, room < 1 ? 0 : room);
      text = '$trimmed $value';
    } else {
      text = '$label${filler * gap}$value';
    }
    line(text, bold: bold);
  }

  /// Writes a full-width rule.
  void divider({String character = '-'}) {
    line(character * width);
  }

  /// Writes empty lines.
  void blank([int lines = 1]) {
    for (var i = 0; i < lines; i++) {
      _bytes.addAll(EscPos.lineFeed);
    }
  }

  /// Writes a QR code for [data].
  void qr(String data, {int moduleSize = 4, Align align = Align.centre}) {
    _bytes.addAll(EscPos.align(_alignCode(align)));
    _bytes.addAll(EscPos.qr(data.codeUnits, moduleSize: moduleSize));
    _bytes.addAll(EscPos.lineFeed);
    _rendered.add(qrPlaceholder);
  }

  /// Writes a Code 128 barcode for [data].
  void barcode(String data, {int height = 80, Align align = Align.centre}) {
    _bytes.addAll(EscPos.align(_alignCode(align)));
    _bytes.addAll(EscPos.barcodeCode128(data.codeUnits, height: height));
    _bytes.addAll(EscPos.lineFeed);
    _rendered.add('[barcode $data]');
  }

  /// Feeds [lines] lines of paper.
  void feed(int lines) => _bytes.addAll(EscPos.feed(lines));

  /// Cuts the paper, if the printer has a cutter.
  void cut({bool partial = false}) =>
      _bytes.addAll(EscPos.cut(partial: partial));

  /// Pulses the cash drawer connected to the printer.
  void openDrawer({int pin = 0}) => _bytes.addAll(EscPos.kickDrawer(pin: pin));

  /// Appends bytes as they are, for commands this builder does not model.
  void raw(List<int> bytes) => _bytes.addAll(bytes);

  /// The complete byte stream: initialise, select the code page, then the body.
  List<int> build() {
    final out = <int>[...EscPos.initialise];
    final index = codePageIndex;
    if (index != null) out.addAll(EscPos.codePage(index));
    out.addAll(_bytes);
    return out;
  }

  /// The receipt so far, without the initialise and code page preamble.
  List<int> get body => List.unmodifiable(_bytes);

  List<int> _encode(String text) =>
      encode(text, codePage, onUnmappable: _unmappable.add);

  static int _alignCode(Align align) => switch (align) {
        Align.left => 0,
        Align.centre => 1,
        Align.right => 2,
      };

  int _shapedLength(String text) => arabicMode == ArabicMode.shaped
      ? ArabicShaper.shape(text).runes.length
      : text.runes.length;

  static String _truncate(String text, int max) {
    final runes = text.runes.toList();
    if (runes.length <= max) return text;
    return String.fromCharCodes(runes.take(max));
  }
}
