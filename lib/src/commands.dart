/// The ESC/POS command bytes this package emits.
///
/// Names follow Epson's reference manual, which every clone printer copies.
/// Anything printer specific (code page numbers, for example) is left to the
/// caller: those tables differ between manufacturers.
abstract final class EscPos {
  /// `ESC @` - reset the printer and clear its buffer.
  static const List<int> initialise = [0x1B, 0x40];

  /// `LF` - move to the next line.
  static const List<int> lineFeed = [0x0A];

  /// `ESC a n` - alignment: 0 left, 1 centre, 2 right.
  static List<int> align(int n) => [0x1B, 0x61, n];

  /// `ESC E n` - emphasis (bold) on or off.
  static List<int> bold(bool on) => [0x1B, 0x45, on ? 1 : 0];

  /// `ESC - n` - underline: 0 off, 1 one dot, 2 two dots.
  static List<int> underline(int thickness) => [0x1B, 0x2D, thickness];

  /// `GS ! n` - character size. `n` is `(width << 4) | height`, both 1-8.
  static List<int> textSize({int width = 1, int height = 1}) =>
      [0x1D, 0x21, ((width - 1) << 4) | (height - 1)];

  /// `ESC t n` - select code page table `n`. The numbers are printer specific.
  static List<int> codePage(int n) => [0x1B, 0x74, n];

  /// `ESC d n` - feed `n` lines.
  static List<int> feed(int lines) => [0x1B, 0x64, lines];

  /// `GS V m` - cut: 0 full, 1 partial.
  static List<int> cut({bool partial = false}) => [0x1D, 0x56, partial ? 1 : 0];

  /// `ESC p m t1 t2` - pulse the cash drawer connected to the printer.
  static List<int> kickDrawer(
          {int pin = 0, int onTime = 120, int offTime = 240}) =>
      [0x1B, 0x70, pin, onTime, offTime];

  /// `GS ( k` - print a QR code. `data` is encoded as UTF-8 bytes.
  static List<int> qr(List<int> data,
      {int moduleSize = 4, int errorCorrection = 49}) {
    final store = <int>[
      0x1D,
      0x28,
      0x6B,
      data.length + 3,
      0x00,
      0x31,
      0x50,
      0x30,
      ...data
    ];
    final size = <int>[0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x43, moduleSize];
    final level = <int>[
      0x1D,
      0x28,
      0x6B,
      0x03,
      0x00,
      0x31,
      0x45,
      errorCorrection
    ];
    final print = <int>[0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x51, 0x30];
    return [...store, ...size, ...level, ...print];
  }

  /// `GS k` - print a Code 128 barcode.
  static List<int> barcodeCode128(List<int> data, {int height = 80}) => [
        0x1D, 0x68, height, // GS h - bar height in dots
        0x1D, 0x77, 2, // GS w - module width
        0x1D, 0x6B, 73, data.length, ...data,
      ];
}
