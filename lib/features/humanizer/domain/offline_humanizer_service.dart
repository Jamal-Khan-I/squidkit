import 'human_score_detector.dart';
import 'humanizer_models.dart';
import 'slop_lexicon.dart';

/// 100% offline, instant pure-Dart humanizer engine.
///
/// Strips invisible watermark characters, replaces approved AI slop clichés
/// (preserving capitalization and leaving URLs, code, and `{{placeholders}}`
/// untouched), and keeps em-dashes & curly quotes strictly opt-in.
class OfflineHumanizerService {
  const OfflineHumanizerService({
    required this.lexicon,
    required this.detector,
  });

  final SlopLexicon lexicon;
  final HumanScoreDetector detector;

  static final RegExp _multiSpaceRegex = RegExp(r'[ \t]{2,}');
  static final RegExp _leadingPunctRegex = RegExp(
    r'^[ \t]*[,.;:][ \t]*',
    multiLine: true,
  );
  static final RegExp _spaceBeforePunctRegex = RegExp(r'[ \t]+([,.;:!?])');
  static final RegExp _blankSpaceLineRegex = RegExp(
    r'^[ \t]+$',
    multiLine: true,
  );
  static final RegExp _tripleNewlineRegex = RegExp(r'\n{3,}');
  static final RegExp _emDashRegex = RegExp(r'\s*\u2014\s*');
  static final RegExp _enDashBetweenDigitsRegex = RegExp(r'\s*\u2013\s*(?=\d)');
  static final RegExp _spacedEnDashRegex = RegExp(r'\s+\u2013\s+');
  static final RegExp _commaPunctRegex = RegExp(r',\s*([,.;:!?])');
  static final RegExp _commaNewlineRegex = RegExp(r',\s*\n');
  static final RegExp _spliceConnectiveRegex = RegExp(
    r',\s*(also|so|still|basically|in the end)\s*,\s*',
  );

  HumanizeResult humanize(
    String input, {
    HumanizeOptions options = const HumanizeOptions(),
    bool relaxSpecificity = true,
  }) {
    final beforeReport = detector.score(
      input,
      relaxSpecificity: relaxSpecificity,
    );

    final protected = ProtectedText.mask(input);
    var working = protected.maskedText;
    var invisibleRemoved = 0;
    var slopReplaced = 0;
    var typographyReplaced = 0;

    // Pass 1: Strip or normalize invisible watermark/format characters.
    if (options.stripInvisible) {
      final (cleaned, count) = _passInvisible(working);
      working = cleaned;
      invisibleRemoved = count;
    }

    // Pass 2: Opt-in typographic normalization (never forced silently).
    if (options.replaceEmDashes ||
        options.replaceCurlyQuotes ||
        options.normalizeOtherTypography) {
      final (cleaned, count) = _passTypographic(working, options);
      working = cleaned;
      typographyReplaced = count;
    }

    // Pass 3: Approved slop clichés replaced longest-first.
    if (options.cleanSlop) {
      final excluded = options.excludedTerms
          .map((t) => t.trim().toLowerCase())
          .toSet();
      final (cleaned, count) = _passLexical(working, excluded);
      working = cleaned;
      slopReplaced = count;
    }

    if (invisibleRemoved > 0 || slopReplaced > 0 || typographyReplaced > 0) {
      working = _tidyWhitespaceAndPunctuation(working);
    }

    final restored = protected.restore(working);
    final afterReport = detector.score(
      restored,
      relaxSpecificity: relaxSpecificity,
    );

    return HumanizeResult(
      cleanedText: restored,
      invisibleRemoved: invisibleRemoved,
      slopReplaced: slopReplaced,
      typographyReplaced: typographyReplaced,
      beforeReport: beforeReport,
      afterReport: afterReport,
    );
  }

  (String, int) _passInvisible(String text) {
    var out = text;
    var removed = 0;

    for (final rule in lexicon.invisible) {
      final matches = rule.regex.allMatches(out).length;
      if (matches == 0) continue;
      removed += matches;
      out = out.replaceAll(
        rule.regex,
        rule.action == InvisibleCharAction.delete ? '' : ' ',
      );
    }

    // Also strip any unlisted invisible format characters.
    final buffer = StringBuffer();
    for (final rune in out.runes) {
      if (HumanScoreDetector.isExtraInvisibleFormatCodePoint(rune)) {
        removed++;
        continue;
      }
      buffer.writeCharCode(rune);
    }

    return (buffer.toString(), removed);
  }

  (String, int) _passTypographic(String text, HumanizeOptions options) {
    var out = text;
    var replaced = 0;

    for (final rule in lexicon.typographic) {
      if (rule.from.isEmpty) continue;
      final shouldApply =
          (rule.isEmDash && options.replaceEmDashes) ||
          (rule.isCurlyQuote && options.replaceCurlyQuotes) ||
          (!rule.isEmDash &&
              !rule.isCurlyQuote &&
              options.normalizeOtherTypography);
      if (!shouldApply) continue;

      final count = rule.from.allMatches(out).length;
      if (count == 0) continue;
      replaced += count;

      if (rule.isEmDash) {
        out = out.replaceAll(_emDashRegex, ', ');
      } else if (rule.id == 'en_dash') {
        out = out
            .replaceAll(_enDashBetweenDigitsRegex, '-')
            .replaceAll(_spacedEnDashRegex, ', ')
            .replaceAll('\u2013', '-');
      } else {
        out = out.replaceAll(rule.from, rule.to);
      }
    }

    out = out
        .replaceAllMapped(_commaPunctRegex, (m) => m.group(1)!)
        .replaceAll(_commaNewlineRegex, '\n');

    return (out, replaced);
  }

  (String, int) _passLexical(String text, Set<String> excluded) {
    var out = text;
    var replaced = 0;

    for (final rule in lexicon.sortedTerms) {
      if (excluded.contains(rule.normalizedKey)) continue;
      out = out.replaceAllMapped(rule.regex, (match) {
        replaced++;
        final source = match.group(0)!;
        if (rule.replace.isEmpty) return '';
        return _matchCase(source, rule.replace);
      });
    }

    return (out, replaced);
  }

  String _tidyWhitespaceAndPunctuation(String text) {
    var out = text
        .replaceAll(_multiSpaceRegex, ' ')
        .replaceAll(_leadingPunctRegex, '')
        .replaceAllMapped(_spaceBeforePunctRegex, (m) => m.group(1)!)
        .replaceAll(_blankSpaceLineRegex, '')
        .replaceAll(_tripleNewlineRegex, '\n\n')
        .replaceAllMapped(_commaPunctRegex, (m) => m.group(1)!)
        .replaceAll(_commaNewlineRegex, '\n')
        .replaceAllMapped(_spliceConnectiveRegex, (m) {
          final word = m.group(1)!;
          return '. ${word[0].toUpperCase()}${word.substring(1)}, ';
        });

    // Collapse horizontal duplicate spaces only; preserve single/double newlines.
    out = out.replaceAll(_multiSpaceRegex, ' ');
    return out;
  }

  static String _matchCase(String source, String replacement) {
    if (replacement.isEmpty || source.isEmpty) return replacement;
    final hasLetters = RegExp(r'[A-Za-z]').hasMatch(source);
    if (hasLetters && source == source.toUpperCase() && source.length > 1) {
      return replacement.toUpperCase();
    }
    final first = source[0];
    if (first == first.toUpperCase() && first != first.toLowerCase()) {
      return replacement[0].toUpperCase() + replacement.substring(1);
    }
    return replacement;
  }
}
