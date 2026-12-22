/// ESC/POS receipt building for Dart and Flutter.
///
/// The library is in four parts that can be used on their own:
///
/// * [ArabicShaper] and [Bidi] turn Arabic text into the presentation forms a
///   thermal printer can print, in visual order.
/// * [encode] maps a string to bytes in one of the supported code pages.
/// * [ReceiptBuilder] composes a receipt (alignment, columns, sizes, QR,
///   barcode, cut) and produces the byte stream.
/// * [MultiPrinter] sends that byte stream to several printers and reports
///   per-printer results.
library;

export 'src/arabic.dart' show ArabicShaper, Bidi, isArabicRune;
export 'src/builder.dart'
    show Align, ArabicMode, CodePage, PaperWidth, ReceiptBuilder;
export 'src/commands.dart' show EscPos;
export 'src/encoder.dart' show encode;
export 'src/transport.dart'
    show MultiPrinter, PrintReport, PrinterResult, PrinterTransport, TcpPrinter;
