# Changelog

## 0.1.0

First release.

- `ArabicShaper` with table-driven joining, lam-alef ligatures and
  vowel-mark transparency.
- `Bidi.toVisual` for receipt lines that mix Arabic, Latin and numbers.
- CP437, CP1256 and CP864 encoding with a presentation-form to base-letter
  fallback and a report of what could not be encoded.
- `ReceiptBuilder`: alignment, text size, bold, underline, two-column rows,
  dividers, QR, Code 128, feed, cut, drawer pulse, raw bytes.
- `TcpPrinter` and `MultiPrinter` with per-printer retries and a result report.
