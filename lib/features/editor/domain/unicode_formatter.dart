import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import 'linkedin_text_metrics.dart';

/// Pure Dart Unicode Mathematical Alphanumeric formatter & accessibility linter.
///
/// Uses numeric code point offsets exclusively so source code stays plain ASCII.
abstract final class UnicodeFormatter {
  // Mathematical Sans-Serif Bold
  static const int _boldUpperStart = 0x1D5D4;
  static const int _boldLowerStart = 0x1D5EE;
  static const int _boldDigitStart = 0x1D7EC;

  // Mathematical Sans-Serif Italic
  static const int _italicUpperStart = 0x1D608;
  static const int _italicLowerStart = 0x1D622;

  // Mathematical Sans-Serif Bold Italic (supported on clear/strip)
  static const int _boldItalicUpperStart = 0x1D63C;
  static const int _boldItalicLowerStart = 0x1D656;

  // Mathematical Serif Bold / Italic / Bold Italic (supported on clear/strip)
  static const int _serifBoldUpperStart = 0x1D400;
  static const int _serifBoldLowerStart = 0x1D41A;
  static const int _serifBoldDigitStart = 0x1D7CE;
  static const int _serifItalicUpperStart = 0x1D434;
  static const int _serifItalicLowerStart = 0x1D44E;
  static const int _serifBoldItalicUpperStart = 0x1D468;
  static const int _serifBoldItalicLowerStart = 0x1D482;

  static const int _italicHException = 0x210E; // Planck constant 'h'

  /// Converts ASCII letters/digits to Unicode Sans-Serif Bold.
  /// If [input] is already bold, toggles back to plain ASCII.
  static String toggleBold(String input) {
    final plain = stripFormatting(input);
    final isAlreadyAllBold =
        input.isNotEmpty &&
        input.runes.any(isBoldRune) &&
        input.runes.every((r) => !_isAsciiAlnum(r));
    if (isAlreadyAllBold) {
      return plain;
    }
    return toBold(plain);
  }

  static String toBold(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      if (rune >= 0x41 && rune <= 0x5A) {
        buffer.writeCharCode(_boldUpperStart + (rune - 0x41));
      } else if (rune >= 0x61 && rune <= 0x7A) {
        buffer.writeCharCode(_boldLowerStart + (rune - 0x61));
      } else if (rune >= 0x30 && rune <= 0x39) {
        buffer.writeCharCode(_boldDigitStart + (rune - 0x30));
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }

  /// Converts ASCII letters to Unicode Sans-Serif Italic.
  /// If [input] is already italic, toggles back to plain ASCII.
  static String toggleItalic(String input) {
    final plain = stripFormatting(input);
    final isAlreadyAllItalic =
        input.isNotEmpty &&
        input != plain &&
        input.runes.every((r) => !_isAsciiLetter(r));
    if (isAlreadyAllItalic) {
      return plain;
    }
    return toItalic(plain);
  }

  static String toItalic(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      if (rune >= 0x41 && rune <= 0x5A) {
        buffer.writeCharCode(_italicUpperStart + (rune - 0x41));
      } else if (rune >= 0x61 && rune <= 0x7A) {
        buffer.writeCharCode(_italicLowerStart + (rune - 0x61));
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }

  /// Converts styled Unicode math alphanumeric characters back to plain ASCII.
  static String stripFormatting(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      final mapped = _toPlainAscii(rune);
      buffer.writeCharCode(mapped ?? rune);
    }
    return buffer.toString();
  }

  static bool isBoldRune(int rune) {
    return (rune >= _boldUpperStart && rune <= _boldUpperStart + 25) ||
        (rune >= _boldLowerStart && rune <= _boldLowerStart + 25) ||
        (rune >= _boldDigitStart && rune <= _boldDigitStart + 9) ||
        (rune >= _serifBoldUpperStart && rune <= _serifBoldUpperStart + 25) ||
        (rune >= _serifBoldLowerStart && rune <= _serifBoldLowerStart + 25) ||
        (rune >= _serifBoldDigitStart && rune <= _serifBoldDigitStart + 9);
  }

  static bool isStyledRune(int rune) => _toPlainAscii(rune) != null;

  static int countStyledRunes(String input) {
    var count = 0;
    for (final rune in input.runes) {
      if (isStyledRune(rune)) count++;
    }
    return count;
  }

  /// Applies a formatting [transform] to the current selection (or active word
  /// if the cursor is collapsed inside/at a word).
  static TextEditingValue applyToSelection(
    TextEditingValue value,
    String Function(String selected) transform,
  ) {
    final text = value.text;
    var start = value.selection.start;
    var end = value.selection.end;

    if (!value.selection.isValid || text.isEmpty) return value;
    if (start > end) {
      final tmp = start;
      start = end;
      end = tmp;
    }

    if (start == end) {
      // Expand to current word so tapping Bold/Italic feels effortless.
      var wordStart = start;
      var wordEnd = end;
      while (wordStart > 0 && !_isWhitespace(text[wordStart - 1])) {
        wordStart--;
      }
      while (wordEnd < text.length && !_isWhitespace(text[wordEnd])) {
        wordEnd++;
      }
      if (wordStart == wordEnd) return value;
      start = wordStart;
      end = wordEnd;
    }

    final before = text.substring(0, start);
    final selected = text.substring(start, end);
    final after = text.substring(end);
    final replaced = transform(selected);

    return TextEditingValue(
      text: '$before$replaced$after',
      selection: TextSelection(
        baseOffset: start,
        extentOffset: start + replaced.length,
      ),
    );
  }

  /// Toggles `- ` list bullets across the line(s) covered by [value.selection].
  static TextEditingValue toggleBulletList(TextEditingValue value) {
    final text = value.text;
    if (text.isEmpty) {
      return const TextEditingValue(
        text: '- ',
        selection: TextSelection.collapsed(offset: 2),
      );
    }

    final rawStart = value.selection.isValid
        ? (value.selection.start < value.selection.end
              ? value.selection.start
              : value.selection.end)
        : text.length;
    final rawEnd = value.selection.isValid
        ? (value.selection.start > value.selection.end
              ? value.selection.start
              : value.selection.end)
        : text.length;

    final lineStart = rawStart == 0
        ? 0
        : (text.lastIndexOf('\n', rawStart - 1) + 1);
    final nextBreak = text.indexOf('\n', rawEnd);
    final lineEnd = nextBreak == -1 ? text.length : nextBreak;

    final block = text.substring(lineStart, lineEnd);
    final lines = block.split('\n');
    final nonEmpty = lines.where((l) => l.trim().isNotEmpty).toList();
    final allBulleted =
        nonEmpty.isNotEmpty &&
        nonEmpty.every((l) => l.trimLeft().startsWith('- '));

    final updated = lines
        .map((line) {
          if (line.trim().isEmpty) return line;
          if (allBulleted) {
            return line.replaceFirstMapped(
              RegExp(r'^(\s*)-\s+'),
              (m) => m.group(1)!,
            );
          }
          if (line.trimLeft().startsWith('- ')) return line;
          return '- $line';
        })
        .join('\n');

    final newText =
        '${text.substring(0, lineStart)}$updated${text.substring(lineEnd)}';
    final wasMultiLineSelection = rawStart != rawEnd && block.contains('\n');
    final nextSelection = wasMultiLineSelection
        ? TextSelection(
            baseOffset: lineStart,
            extentOffset: lineStart + updated.length,
          )
        : TextSelection.collapsed(
            offset: (rawEnd + (updated.length - block.length)).clamp(
              0,
              newText.length,
            ),
          );
    return TextEditingValue(text: newText, selection: nextSelection);
  }

  /// Removes awkward triple+ blank lines, trailing line spaces, and normalizes line breaks.
  static String cleanSpacing(String text) {
    final normalized = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final trimmedLines = normalized
        .split('\n')
        .map((line) => line.replaceFirst(RegExp(r'[ \t]+$'), ''))
        .join('\n');
    return trimmedLines.replaceAll(RegExp(r'\n{3,}'), '\n\n').trimRight();
  }

  static int? _toPlainAscii(int rune) {
    if (rune == _italicHException) return 0x68; // 'h'
    if (rune >= _boldUpperStart && rune <= _boldUpperStart + 25) {
      return 0x41 + (rune - _boldUpperStart);
    }
    if (rune >= _boldLowerStart && rune <= _boldLowerStart + 25) {
      return 0x61 + (rune - _boldLowerStart);
    }
    if (rune >= _boldDigitStart && rune <= _boldDigitStart + 9) {
      return 0x30 + (rune - _boldDigitStart);
    }
    if (rune >= _italicUpperStart && rune <= _italicUpperStart + 25) {
      return 0x41 + (rune - _italicUpperStart);
    }
    if (rune >= _italicLowerStart && rune <= _italicLowerStart + 25) {
      return 0x61 + (rune - _italicLowerStart);
    }
    if (rune >= _boldItalicUpperStart && rune <= _boldItalicUpperStart + 25) {
      return 0x41 + (rune - _boldItalicUpperStart);
    }
    if (rune >= _boldItalicLowerStart && rune <= _boldItalicLowerStart + 25) {
      return 0x61 + (rune - _boldItalicLowerStart);
    }
    if (rune >= _serifBoldUpperStart && rune <= _serifBoldUpperStart + 25) {
      return 0x41 + (rune - _serifBoldUpperStart);
    }
    if (rune >= _serifBoldLowerStart && rune <= _serifBoldLowerStart + 25) {
      return 0x61 + (rune - _serifBoldLowerStart);
    }
    if (rune >= _serifBoldDigitStart && rune <= _serifBoldDigitStart + 9) {
      return 0x30 + (rune - _serifBoldDigitStart);
    }
    if (rune >= _serifItalicUpperStart && rune <= _serifItalicUpperStart + 25) {
      return 0x41 + (rune - _serifItalicUpperStart);
    }
    if (rune >= _serifItalicLowerStart && rune <= _serifItalicLowerStart + 25) {
      return 0x61 + (rune - _serifItalicLowerStart);
    }
    if (rune >= _serifBoldItalicUpperStart &&
        rune <= _serifBoldItalicUpperStart + 25) {
      return 0x41 + (rune - _serifBoldItalicUpperStart);
    }
    if (rune >= _serifBoldItalicLowerStart &&
        rune <= _serifBoldItalicLowerStart + 25) {
      return 0x61 + (rune - _serifBoldItalicLowerStart);
    }
    return null;
  }

  static bool _isAsciiLetter(int rune) =>
      (rune >= 0x41 && rune <= 0x5A) || (rune >= 0x61 && rune <= 0x7A);

  static bool _isAsciiAlnum(int rune) =>
      _isAsciiLetter(rune) || (rune >= 0x30 && rune <= 0x39);

  static bool _isWhitespace(String ch) =>
      ch == ' ' || ch == '\n' || ch == '\t' || ch == '\r';
}

enum AccessibilityWarningKind { unicodeStyling, wallOfText }

class AccessibilityWarning {
  const AccessibilityWarning({
    required this.kind,
    required this.title,
    required this.message,
  });

  final AccessibilityWarningKind kind;
  final String title;
  final String message;
}

/// Non-blocking accessibility & readability linter for LinkedIn posts.
abstract final class AccessibilityLinter {
  static List<AccessibilityWarning> inspect(
    String text, {
    required TextStyle feedStyle,
    double feedWidth = kLinkedInMobileTextWidth,
    TextScaler textScaler = TextScaler.noScaling,
  }) {
    final warnings = <AccessibilityWarning>[];
    if (text.trim().isEmpty) return warnings;

    // 1. Excessive Unicode bold/italic warning for screen readers.
    final styledCount = UnicodeFormatter.countStyledRunes(text);
    final totalLetters = RegExp(
      r'\p{L}',
      unicode: true,
    ).allMatches(text).length;
    final ratio = totalLetters == 0 ? 0.0 : styledCount / totalLetters;
    if (styledCount >= 24 || (styledCount >= 12 && ratio > 0.18)) {
      warnings.add(
        AccessibilityWarning(
          kind: AccessibilityWarningKind.unicodeStyling,
          title: 'Heavy Unicode styling ($styledCount chars)',
          message: 'Screen readers often spell out styled Unicode letters awkwardly. Reserve it for a short hook or heading.',
        ),
      );
    }

    // 2. Dense 5+ line wall-of-text paragraphs.
    final paragraphs = text
        .replaceAll('\r\n', '\n')
        .split('\n\n')
        .where((p) => p.trim().isNotEmpty);
    var denseParagraphCount = 0;
    for (final p in paragraphs) {
      // Split single-line breaks inside a paragraph only when visually continuous.
      final lineCount = LinkedInFoldCalculator.measureParagraphLines(
        paragraph: p,
        style: feedStyle,
        width: feedWidth,
        textScaler: textScaler,
      );
      if (lineCount >= 5) {
        denseParagraphCount++;
      }
    }

    if (denseParagraphCount > 0) {
      warnings.add(
        AccessibilityWarning(
          kind: AccessibilityWarningKind.wallOfText,
          title: denseParagraphCount == 1
              ? '1 dense paragraph (5+ lines)'
              : '$denseParagraphCount dense paragraphs (5+ lines)',
          message: 'Breaking long blocks into 2–3 line beats makes mobile reading much easier.',
        ),
      );
    }

    return warnings;
  }
}
