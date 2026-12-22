import 'tables.dart';

/// Arabic presentation forms.
///
/// Thermal printers have no font engine: they print a byte as one glyph. Arabic
/// letters are written joined to their neighbours, so the text has to be
/// converted to the *presentation forms* (Unicode block U+FE70-U+FEFF) before
/// it is encoded, unless the printer's own firmware does the shaping for you.
///
/// [ArabicShaper.shape] does that conversion. The joining rules come from the
/// tables in `tables.dart`, which are generated from the Unicode character
/// database: a letter joins to the following letter if it has an initial form,
/// and to the previous one if it has a final form. That single rule covers the
/// right-joining letters (ا د ذ ر ز و) without a hand-written list.
abstract final class ArabicShaper {
  /// Tatweel (U+0640), the letter-stretching character. It joins on both sides
  /// and has no presentation form of its own.
  static const int _tatweel = 0x0640;

  /// The alef variants a lam can ligate with.
  static const Set<int> _alefVariants = {0x0622, 0x0623, 0x0625, 0x0627};

  /// Whether [rune] is a letter this package shapes.
  ///
  /// Covers the Arabic block and the supplementary blocks in common use
  /// (Arabic Supplement, Arabic Extended-A, Arabic Presentation Forms are
  /// already shaped and are passed through).
  static bool isLetter(int rune) =>
      (rune >= 0x0620 && rune <= 0x064A) ||
      (rune >= 0x066E && rune <= 0x06D3) ||
      (rune >= 0x06FA && rune <= 0x06FF) ||
      (rune >= 0x0750 && rune <= 0x077F) ||
      (rune >= 0x08A0 && rune <= 0x08C7);

  /// Combining marks (harakat, shadda, sukun) that sit on a letter without
  /// breaking the join between two letters.
  static bool isTransparent(int rune) =>
      (rune >= 0x0610 && rune <= 0x061A) ||
      (rune >= 0x064B && rune <= 0x065F) ||
      rune == 0x0670 ||
      (rune >= 0x06D6 && rune <= 0x06DC) ||
      (rune >= 0x06DF && rune <= 0x06E8) ||
      (rune >= 0x06EA && rune <= 0x06ED) ||
      (rune >= 0x08D3 && rune <= 0x08E1) ||
      (rune >= 0x08E3 && rune <= 0x08FF);

  static bool _joinsForward(int rune) =>
      initialForms.containsKey(rune) || rune == _tatweel;

  static bool _joinsBackward(int rune) =>
      finalForms.containsKey(rune) || rune == _tatweel;

  /// Shapes [input], leaving Latin text, digits and punctuation untouched.
  static String shape(String input) {
    final runes = input.runes.toList();
    final out = <int>[];
    // Whether the last character written can join to the character after it.
    var previousJoinsForward = false;

    var i = 0;
    while (i < runes.length) {
      final rune = runes[i];

      if (isTransparent(rune)) {
        // A mark belongs to the letter before it and does not break the join.
        out.add(rune);
        i++;
        continue;
      }
      if (!isLetter(rune) && rune != _tatweel) {
        previousJoinsForward = false;
        out.add(rune);
        i++;
        continue;
      }
      if (rune == _tatweel) {
        // Tatweel is dual-joining: it stretches the join and passes it on.
        out.add(rune);
        previousJoinsForward = true;
        i++;
        continue;
      }

      // Look past marks for the next letter that can join.
      int? next;
      var j = i + 1;
      while (j < runes.length) {
        final candidate = runes[j];
        if (isTransparent(candidate)) {
          j++;
          continue;
        }
        next = candidate;
        break;
      }

      final joinsPrevious = previousJoinsForward && _joinsBackward(rune);

      // Lam followed by an alef becomes one glyph, so the alef is consumed.
      if (rune == 0x0644 && next != null && _alefVariants.contains(next)) {
        final ligature =
            joinsPrevious ? lamAlefFinal[next] : lamAlefIsolated[next];
        if (ligature != null) {
          out.add(ligature);
          previousJoinsForward = false;
          i = j + 1;
          continue;
        }
      }

      final joinsNext = next != null &&
          _joinsForward(rune) &&
          (_joinsBackward(next) || next == _tatweel);

      final form = _pickForm(rune, joinsPrevious, joinsNext);
      out.add(form);
      previousJoinsForward = joinsNext;
      i++;
    }

    return String.fromCharCodes(out);
  }

  static int _pickForm(int rune, bool joinsPrevious, bool joinsNext) {
    if (joinsPrevious && joinsNext) {
      return medialForms[rune] ??
          initialForms[rune] ??
          finalForms[rune] ??
          rune;
    }
    if (joinsPrevious) {
      return finalForms[rune] ?? isolatedForms[rune] ?? rune;
    }
    if (joinsNext) {
      return initialForms[rune] ?? isolatedForms[rune] ?? rune;
    }
    return isolatedForms[rune] ?? rune;
  }
}

/// Whether [rune] is an Arabic or Hebrew letter, used for direction detection.
bool isArabicRune(int rune) =>
    (rune >= 0x0600 && rune <= 0x06FF) ||
    (rune >= 0x0750 && rune <= 0x077F) ||
    (rune >= 0x08A0 && rune <= 0x08FF) ||
    (rune >= 0xFB50 && rune <= 0xFDFF) ||
    (rune >= 0xFE70 && rune <= 0xFEFF) ||
    (rune >= 0x0590 && rune <= 0x05FF);

/// Reorders a line for a printer that prints left to right.
///
/// This is not the full Unicode bidi algorithm. It covers what a receipt
/// actually contains: a line is either mostly Arabic or mostly Latin, with
/// numbers, prices and short Latin words embedded in it. Neutral characters
/// (spaces, punctuation) stay with the run before them, which is what keeps
/// `كافيه 25` from printing as `كافيه25`.
abstract final class Bidi {
  static const Map<int, int> _mirror = {
    0x28: 0x29,
    0x29: 0x28,
    0x5B: 0x5D,
    0x5D: 0x5B,
    0x7B: 0x7D,
    0x7D: 0x7B,
    0x3C: 0x3E,
    0x3E: 0x3C,
  };

  /// Whether the first strong character in [text] is Arabic.
  static bool isRtl(String text) {
    for (final rune in text.runes) {
      if (isArabicRune(rune)) return true;
      if (_isLatinLetter(rune)) return false;
    }
    return false;
  }

  /// Returns [text] in the order the printer has to print it.
  ///
  /// An Arabic line is reversed run by run; a Latin line keeps its order and
  /// only its Arabic words are reversed.
  static String toVisual(String text) {
    final runs = _split(text);
    final rtlParagraph = isRtl(text);
    final buffer = StringBuffer();

    if (rtlParagraph) {
      for (final run in runs.reversed) {
        buffer.write(run.kind == _Class.rtl ? _reverse(run.text) : run.text);
      }
    } else {
      for (final run in runs) {
        buffer.write(run.kind == _Class.rtl ? _reverse(run.text) : run.text);
      }
    }
    return buffer.toString();
  }

  static List<_Run> _split(String text) {
    final runs = <_Run>[];
    final buffer = StringBuffer();
    var current = _Class.neutral;

    void flush() {
      if (buffer.isEmpty) return;
      runs.add(_Run(buffer.toString(), current));
      buffer.clear();
    }

    for (final rune in text.runes) {
      final kind = _classOf(rune);
      if (kind != current) {
        flush();
        current = kind;
      }
      buffer.writeCharCode(rune);
    }
    flush();
    return _resolveNeutrals(runs);
  }

  /// A neutral run between two runs of the same direction belongs to them:
  /// that is what keeps `ج.م` in one piece and `كافيه 25` in two.
  static List<_Run> _resolveNeutrals(List<_Run> runs) {
    final resolved = <_Run>[];
    for (var i = 0; i < runs.length; i++) {
      final run = runs[i];
      if (run.kind != _Class.neutral) {
        resolved.add(run);
        continue;
      }
      _Class? before;
      for (var j = i - 1; j >= 0; j--) {
        if (runs[j].kind != _Class.neutral) {
          before = runs[j].kind;
          break;
        }
      }
      _Class? after;
      for (var j = i + 1; j < runs.length; j++) {
        if (runs[j].kind != _Class.neutral) {
          after = runs[j].kind;
          break;
        }
      }
      resolved.add(_Run(run.text,
          before != null && before == after ? before : _Class.neutral));
    }
    // Merge neighbours that now share a direction.
    final merged = <_Run>[];
    for (final run in resolved) {
      if (merged.isNotEmpty && merged.last.kind == run.kind) {
        merged[merged.length - 1] = _Run(merged.last.text + run.text, run.kind);
      } else {
        merged.add(run);
      }
    }
    return merged;
  }

  static _Class _classOf(int rune) {
    if (isArabicRune(rune)) return _Class.rtl;
    if (_isLatinLetter(rune) || _isDigit(rune)) return _Class.ltr;
    return _Class.neutral;
  }

  static bool _isLatinLetter(int rune) =>
      (rune >= 0x41 && rune <= 0x5A) || (rune >= 0x61 && rune <= 0x7A);

  static bool _isDigit(int rune) =>
      (rune >= 0x30 && rune <= 0x39) || (rune >= 0x0660 && rune <= 0x0669);

  static String _reverse(String text) {
    final out = <int>[];
    for (final rune in text.runes) {
      out.add(_mirror[rune] ?? rune);
    }
    return String.fromCharCodes(out.reversed);
  }
}

enum _Class { rtl, ltr, neutral }

class _Run {
  const _Run(this.text, this.kind);
  final String text;
  final _Class kind;
}
