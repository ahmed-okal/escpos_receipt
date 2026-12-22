import 'tables.dart';

/// A printer code page: the mapping from characters to the bytes the printer
/// turns into glyphs.
///
/// Which one to use depends on the printer and on how it handles Arabic:
///
/// * [cp437] - the Western default. Latin only.
/// * [cp1256] - Windows Arabic. Contains the *base* Arabic letters, no
///   presentation forms, so it only prints Arabic correctly on firmware that
///   does its own shaping. Pair it with `ArabicMode.raw`.
/// * [cp864] - IBM Arabic PC. Contains the *presentation forms* instead of the
///   base letters, so it needs shaped text. Pair it with `ArabicMode.shaped`.
enum CodePage {
  /// IBM code page 437.
  cp437(cp437Table, 'CP437'),

  /// Windows-1256.
  cp1256(cp1256Table, 'CP1256'),

  /// IBM code page 864 (Arabic).
  cp864(cp864Table, 'CP864');

  const CodePage(this._table, this.label);

  final Map<int, int> _table;

  /// The name printers put on this table in their manuals.
  final String label;

  /// The byte for [rune], or null when this code page has no glyph for it.
  int? byteFor(int rune) => _table[rune];

  /// Whether this table can print [rune] at all.
  bool covers(int rune) => _table.containsKey(rune);

  /// Reverse lookups, built once per code page and kept.
  static final Map<int, Map<int, int>> _reverseCache = {};

  /// The character [byte] prints as, or null when the page leaves it undefined.
  int? runeFor(int byte) {
    final reverse = _reverseCache.putIfAbsent(
      index,
      () => {for (final entry in _table.entries) entry.value: entry.key},
    );
    return reverse[byte];
  }
}

/// Encodes [text] in [page].
///
/// A shaped presentation form the code page does not have falls back to its
/// base letter when the page has that, so a printer with a partial table
/// prints a letter that reads slightly disconnected instead of a `?`. Anything
/// still unmapped becomes `?`, which is what a receipt should show: a visible
/// gap rather than a wrong price. Pass [onUnmappable] to log those.
List<int> encode(
  String text,
  CodePage page, {
  bool fallBackToBase = true,
  void Function(int rune)? onUnmappable,
}) {
  final out = <int>[];
  for (final rune in text.runes) {
    final direct = page.byteFor(rune);
    if (direct != null) {
      out.add(direct);
      continue;
    }
    if (fallBackToBase) {
      final base = formToBase[rune];
      if (base != null) {
        final byte = page.byteFor(base);
        if (byte != null) {
          out.add(byte);
          continue;
        }
      }
    }
    onUnmappable?.call(rune);
    out.add(0x3F); // '?'
  }
  return out;
}
