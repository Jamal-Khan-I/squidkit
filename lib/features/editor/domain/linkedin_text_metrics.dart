import 'package:flutter/painting.dart';

/// Standard LinkedIn post maximum length (UTF-16 code units, matching
/// LinkedIn's web/mobile composer counting of spaces, newlines, and surrogate pairs).
const int kLinkedInMaxChars = 3000;
const int kLinkedInWarningThreshold = 2700;
const int kLinkedInDangerThreshold = 2950;

/// Approximate feed text column widths (card width minus 16px horizontal padding each side).
const double kLinkedInMobileCardWidth = 360;
const double kLinkedInMobileTextWidth = 328;
const double kLinkedInDesktopCardWidth = 555;
const double kLinkedInDesktopTextWidth = 523;

/// Soft character & line fold limits matching LinkedIn's `"…see more"` behavior.
const int kLinkedInMobileFoldChars = 140;
const int kLinkedInMobileFoldLines = 3;
const int kLinkedInDesktopFoldChars = 210;
const int kLinkedInDesktopFoldLines = 3;

enum CharLimitTone { normal, warning, critical }

/// Normalized LinkedIn character count breakdown.
class LinkedInCharCount {
  const LinkedInCharCount({
    required this.totalUnits,
    required this.runeCount,
    required this.wordCount,
    required this.surrogateExtraUnits,
  });

  /// UTF-16 code units after normalizing `\r\n` -> `\n` (LinkedIn's 3,000 limit).
  final int totalUnits;

  /// Unicode scalar count (runes).
  final int runeCount;

  /// Plain word count.
  final int wordCount;

  /// Extra units consumed by surrogate-pair characters (emojis / Unicode bold/italic).
  final int surrogateExtraUnits;

  int get remaining => kLinkedInMaxChars - totalUnits;

  bool get isOverLimit => totalUnits > kLinkedInMaxChars;

  CharLimitTone get tone {
    if (totalUnits >= kLinkedInDangerThreshold) return CharLimitTone.critical;
    if (totalUnits >= kLinkedInWarningThreshold) return CharLimitTone.warning;
    return CharLimitTone.normal;
  }
}

final RegExp _wordMatchRegex = RegExp(
  r"[\p{L}\p{N}]+(?:['’][\p{L}]+)*",
  unicode: true,
);

/// Counts spaces, line breaks, and surrogate-pair Unicode/emojis accurately
/// against LinkedIn's 3,000-character limit.
LinkedInCharCount measureLinkedInText(String rawText) {
  final normalized = rawText.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final totalUnits = normalized.length;
  final runeCount = normalized.runes.length;
  final wordCount = countWords(normalized);
  final surrogateExtraUnits = totalUnits - runeCount;

  return LinkedInCharCount(
    totalUnits: totalUnits,
    runeCount: runeCount,
    wordCount: wordCount,
    surrogateExtraUnits: surrogateExtraUnits < 0 ? 0 : surrogateExtraUnits,
  );
}

int countWords(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return 0;
  return _wordMatchRegex.allMatches(trimmed).length;
}

/// Result of computing LinkedIn's `"…see more"` fold cutoff for a target viewport.
class FoldCutoffResult {
  const FoldCutoffResult({
    required this.cutoffOffset,
    required this.isTruncated,
    required this.visualLineCount,
    required this.foldLineY,
    required this.hitByBlankLines,
  });

  /// Safe UTF-16 offset where `"…see more"` truncates the post.
  final int cutoffOffset;

  /// Whether any content remains hidden after the fold.
  final bool isTruncated;

  /// Number of visual lines occupied by the full text at target width.
  final int visualLineCount;

  /// Y coordinate (in editor coordinates when computed for the editor canvas)
  /// directly below the last visible line before the fold.
  final double foldLineY;

  /// True when line wrapping or blank lines triggered the fold before the char cap.
  final bool hitByBlankLines;
}

/// Snapshot of both mobile and desktop fold metrics for the live editor overlay.
class DualFoldMetrics {
  const DualFoldMetrics({required this.mobile, required this.desktop});

  final FoldCutoffResult mobile;
  final FoldCutoffResult desktop;
}

/// Real `TextPainter`-based calculator for LinkedIn's mobile & desktop folds.
abstract final class LinkedInFoldCalculator {
  /// Computes cutoff offset in [rawText] for either mobile or desktop feed rules.
  static FoldCutoffResult compute({
    required String rawText,
    required TextStyle feedStyle,
    required double feedTextWidth,
    required int maxChars,
    required int maxLines,
    TextStyle? editorStyle,
    double? editorTextWidth,
    TextScaler textScaler = TextScaler.noScaling,
    TextDirection textDirection = TextDirection.ltr,
  }) {
    final text = rawText.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    if (text.isEmpty || feedTextWidth <= 0) {
      return const FoldCutoffResult(
        cutoffOffset: 0,
        isTruncated: false,
        visualLineCount: 0,
        foldLineY: 0,
        hitByBlankLines: false,
      );
    }

    final painter = TextPainter(
      text: TextSpan(text: text, style: feedStyle),
      textDirection: textDirection,
      textScaler: textScaler,
    )..layout(maxWidth: feedTextWidth);

    final metrics = painter.computeLineMetrics();
    final visualLineCount = metrics.length;

    // 1. Determine offset at the end of `maxLines` (blank lines count as full lines).
    var lineCutoffOffset = text.length;
    var truncatedByLines = false;
    if (visualLineCount > maxLines) {
      truncatedByLines = true;
      final targetLine = metrics[maxLines - 1];
      // Sample just inside the right edge of the target line's vertical band.
      final probeY = targetLine.baseline - (targetLine.ascent * 0.25);
      final pos = painter.getPositionForOffset(Offset(feedTextWidth, probeY));
      lineCutoffOffset = pos.offset.clamp(0, text.length);

      // Guard against empty lines where getPositionForOffset lands on the newline itself.
      if (lineCutoffOffset < text.length && text[lineCutoffOffset] == '\n') {
        // Keep everything before the trailing newline that closes line `maxLines`.
      }
    }

    // 2. Also apply the soft LinkedIn character cutoff.
    final safeCharCap = _clampOutsideSurrogatePair(text, maxChars);
    final truncatedByChars = text.length > safeCharCap;

    int cutoffOffset;
    var hitByBlankLines = false;
    if (truncatedByLines && lineCutoffOffset <= safeCharCap) {
      cutoffOffset = lineCutoffOffset;
      hitByBlankLines = true;
    } else if (truncatedByChars) {
      cutoffOffset = _snapBackToWordBoundary(text, safeCharCap);
    } else {
      cutoffOffset = text.length;
    }

    // Strip trailing whitespace right before "…see more" without eating surrogate pairs.
    if (cutoffOffset < text.length) {
      while (cutoffOffset > 0 &&
          (text[cutoffOffset - 1] == ' ' || text[cutoffOffset - 1] == '\t')) {
        cutoffOffset--;
      }
      // Trim trailing newline at exact fold point for crisp preview rendering.
      while (cutoffOffset > 0 && text[cutoffOffset - 1] == '\n') {
        cutoffOffset--;
      }
    }

    cutoffOffset = _clampOutsideSurrogatePair(text, cutoffOffset);
    final isTruncated = cutoffOffset < text.trimRight().length;

    // 3. Compute Y coordinate in the editor canvas (or feed canvas if omitted).
    final overlayPainter =
        (editorStyle != null && editorTextWidth != null && editorTextWidth > 0)
        ? (TextPainter(
            text: TextSpan(text: text, style: editorStyle),
            textDirection: textDirection,
            textScaler: textScaler,
          )..layout(maxWidth: editorTextWidth))
        : painter;

    final foldLineY = _measureLineBottomY(
      overlayPainter,
      offset: cutoffOffset,
      fallbackStyle: editorStyle ?? feedStyle,
    );

    if (overlayPainter != painter) {
      overlayPainter.dispose();
    }
    painter.dispose();

    return FoldCutoffResult(
      cutoffOffset: cutoffOffset,
      isTruncated: isTruncated,
      visualLineCount: visualLineCount,
      foldLineY: foldLineY,
      hitByBlankLines: hitByBlankLines,
    );
  }

  /// Computes both mobile and desktop fold metrics in a single clean call.
  static DualFoldMetrics computeDual({
    required String rawText,
    required TextStyle feedStyle,
    required TextStyle editorStyle,
    required double editorTextWidth,
    TextScaler textScaler = TextScaler.noScaling,
  }) {
    final mobile = compute(
      rawText: rawText,
      feedStyle: feedStyle,
      feedTextWidth: kLinkedInMobileTextWidth,
      maxChars: kLinkedInMobileFoldChars,
      maxLines: kLinkedInMobileFoldLines,
      editorStyle: editorStyle,
      editorTextWidth: editorTextWidth,
      textScaler: textScaler,
    );

    final desktop = compute(
      rawText: rawText,
      feedStyle: feedStyle,
      feedTextWidth: kLinkedInDesktopTextWidth,
      maxChars: kLinkedInDesktopFoldChars,
      maxLines: kLinkedInDesktopFoldLines,
      editorStyle: editorStyle,
      editorTextWidth: editorTextWidth,
      textScaler: textScaler,
    );

    return DualFoldMetrics(mobile: mobile, desktop: desktop);
  }

  /// Counts how many visual lines a single paragraph occupies at [width].
  static int measureParagraphLines({
    required String paragraph,
    required TextStyle style,
    required double width,
    TextScaler textScaler = TextScaler.noScaling,
  }) {
    final trimmed = paragraph.trim();
    if (trimmed.isEmpty || width <= 0) return 0;
    final painter = TextPainter(
      text: TextSpan(text: trimmed, style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout(maxWidth: width);
    final lines = painter.computeLineMetrics().length;
    painter.dispose();
    return lines;
  }

  static double _measureLineBottomY(
    TextPainter painter, {
    required int offset,
    required TextStyle fallbackStyle,
  }) {
    final text = painter.text?.toPlainText() ?? '';
    final textLength = text.length;
    var clampedOffset = offset.clamp(0, textLength);
    // Measure at the last visible character before the cutoff so a trailing
    // line break never bumps the caret down onto the following blank line.
    while (clampedOffset > 0 && text[clampedOffset - 1] == '\n') {
      clampedOffset--;
    }
    final probeOffset = clampedOffset > 0 ? clampedOffset - 1 : 0;
    final caret = painter.getOffsetForCaret(
      TextPosition(offset: probeOffset),
      Rect.zero,
    );
    final metrics = painter.computeLineMetrics();
    final lineHeight =
        (fallbackStyle.fontSize ?? 16) * (fallbackStyle.height ?? 1.45);
    final caretMidY = caret.dy + (lineHeight * 0.45);

    if (metrics.isNotEmpty) {
      for (final line in metrics) {
        final lineTop = line.baseline - line.ascent;
        final lineBottom = line.baseline + line.descent;
        if (caretMidY >= lineTop && caretMidY <= lineBottom) {
          return lineBottom + 2;
        }
      }
      return metrics.last.baseline + metrics.last.descent + 2;
    }
    return caret.dy + lineHeight + 2;
  }

  /// Avoids splitting a UTF-16 surrogate pair in half.
  static int _clampOutsideSurrogatePair(String text, int rawIndex) {
    final index = rawIndex.clamp(0, text.length);
    if (index > 0 && index < text.length) {
      final prev = text.codeUnitAt(index - 1);
      final curr = text.codeUnitAt(index);
      final isHigh = prev >= 0xD800 && prev <= 0xDBFF;
      final isLow = curr >= 0xDC00 && curr <= 0xDFFF;
      if (isHigh && isLow) {
        return index - 1;
      }
    }
    return index;
  }

  static int _snapBackToWordBoundary(String text, int index) {
    final clamped = _clampOutsideSurrogatePair(text, index);
    if (clamped >= text.length) return text.length;
    if (text[clamped] == ' ' || text[clamped] == '\n') return clamped;
    final lookbackLimit = (clamped - 24).clamp(0, clamped);
    for (var i = clamped; i > lookbackLimit; i--) {
      final ch = text[i];
      if (ch == ' ' || ch == '\n' || ch == '\t') {
        return i;
      }
    }
    return clamped;
  }
}
