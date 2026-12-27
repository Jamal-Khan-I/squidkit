import 'dart:math' as math;

import 'humanizer_models.dart';
import 'slop_lexicon.dart';

/// Pure Dart utility for protecting URLs, code spans, and template placeholders
/// while running slop detection or replacements.
final class ProtectedText {
  const ProtectedText(this.maskedText, this.tokens);

  final String maskedText;
  final List<String> tokens;

  static final RegExp _protectedPattern = RegExp(
    r'```[\s\S]*?```|`[^`\n]+`|https?://[^\s)\]>]+|www\.[^\s)\]>]+|[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}|\{\{[^{}\n]+\}\}',
  );

  static ProtectedText mask(String input) {
    final tokens = <String>[];
    final masked = input.replaceAllMapped(_protectedPattern, (match) {
      final token = '\u0000P${tokens.length}\u0000';
      tokens.add(match.group(0)!);
      return token;
    });
    return ProtectedText(masked, tokens);
  }

  String restore(String value) {
    var out = value;
    for (var i = 0; i < tokens.length; i++) {
      out = out.replaceAll('\u0000P$i\u0000', tokens[i]);
    }
    return out;
  }
}

/// 100% offline 5-check Human Score heuristic engine modeled on public AI signals.
///
/// Zero network calls, pre-compiled regexes, runs in well under 15ms on a
/// 3,000-character LinkedIn post.
class HumanScoreDetector {
  const HumanScoreDetector(this.lexicon);

  final SlopLexicon lexicon;

  static final RegExp _sentenceRegex = RegExp(r'[^.!?\n]+[.!?]*');
  static final RegExp _wordRegex = RegExp(r"[A-Za-z0-9]+(?:['’][A-Za-z]+)*");
  static final RegExp _contractionRegex = RegExp(
    r"\b[A-Za-z]+['’](?:s|t|re|ve|ll|d|m)\b",
    caseSensitive: false,
  );
  static final RegExp _pronounRegex = RegExp(
    r'\b(?:i|me|my|mine|myself|we|us|our|ours|you|your|yours)\b',
    caseSensitive: false,
  );
  static final RegExp _numberRegex = RegExp(
    r'(?:[$€£₹]\s?\d[\d,.]*|\b\d[\d,.]*%?\b)',
  );
  static final RegExp _properNounRegex = RegExp(
    r'(?<![.!?\n]\s)(?<!^)(?<![\n])\b[A-Z][a-z]{2,}\b',
    multiLine: true,
  );
  static final RegExp _narrativeMarkerRegex = RegExp(
    r'\b(?:yesterday|today|tonight|tomorrow|last\s+(?:week|month|year|night|monday|tuesday|wednesday|thursday|friday|saturday|sunday)|this\s+(?:morning|week|month|year)|minutes?\s+ago|hours?\s+ago|years?\s+ago|remember|coffee|office|desk|call|room|hallway|email|phone|mom|dad|manager|mentor|friend|team|client|customer|told\s+me|asked\s+me|i\s+felt|i\s+realized|walked|sat|laughed|paused)\b',
    caseSensitive: false,
  );
  static final RegExp _bulletLineRegex = RegExp(
    r'^\s*(?:[-*\u2022]|\d+[.)])\s+(.+)$',
    multiLine: true,
  );
  static final RegExp _placeholderRegex = RegExp(r'\{\{[^{}\n]+\}\}');
  static final RegExp _hashtagRegex = RegExp(r'(?<![A-Za-z0-9])#[A-Za-z0-9_]+');

  /// Evaluates [text] across all 5 checks.
  ///
  /// [relaxSpecificity] defaults to `true` so personal stories are never
  /// unfairly penalized for lacking hard statistics.
  HumanScoreReport score(String text, {bool relaxSpecificity = true}) {
    final stopwatch = Stopwatch()..start();
    final protected = ProtectedText.mask(text);
    final scanText = protected.maskedText;
    final words = _wordRegex.allMatches(scanText).toList(growable: false);
    final wordCount = words.length;
    final charCount = text.replaceAll('\r\n', '\n').length;

    final invisibleHits = _scanInvisible(text);
    final typographicHits = _scanTypographic(scanText);
    final slopHits = _scanSlop(scanText);
    final structureFlags = _scanStructures(text, scanText);
    final placeholders = _placeholderRegex
        .allMatches(text)
        .map((m) => m.group(0)!)
        .toSet()
        .toList(growable: false);

    final burstiness = _checkBurstiness(scanText);
    final specificity = _checkSpecificity(
      scanText,
      wordCount: wordCount,
      relaxSpecificity: relaxSpecificity,
    );
    final slopDensity = _checkSlopDensity(slopHits, wordCount: wordCount);
    final fingerprint = _checkFingerprint(
      text,
      invisibleHits: invisibleHits,
      typographicHits: typographicHits,
    );
    final voice = _checkVoice(
      scanText,
      wordCount: wordCount,
      structureFlags: structureFlags,
    );

    final checks = List<HumanCheckResult>.unmodifiable([
      burstiness,
      specificity,
      slopDensity,
      fingerprint,
      voice,
    ]);

    final scores = checks.map((c) => c.score).toList(growable: false);
    final mean = scores.reduce((a, b) => a + b) / scores.length;
    final minScore = scores.reduce(math.min);
    final overall = _clamp(mean * 0.60 + minScore * 0.40);
    final weakest = checks.reduce((a, b) => a.score <= b.score ? a : b);

    stopwatch.stop();
    return HumanScoreReport(
      checks: checks,
      overallScore: overall,
      verdict: HumanVerdict.fromScore(overall),
      weakestCheck: weakest,
      invisibleHits: invisibleHits,
      slopHits: slopHits,
      typographicHits: typographicHits,
      structureFlags: structureFlags,
      unresolvedPlaceholders: placeholders,
      isSpecificityRelaxed: relaxSpecificity,
      wordCount: wordCount,
      charCount: charCount,
      elapsedMicros: stopwatch.elapsedMicroseconds,
    );
  }

  /// Exposed helper for checking extra Unicode format code points not in the
  /// explicit lexicon list (Category Cf invisible controls).
  static bool isExtraInvisibleFormatCodePoint(int cp) {
    return cp == 0x034F ||
        cp == 0x17B4 ||
        cp == 0x17B5 ||
        cp == 0x2028 ||
        cp == 0x2029 ||
        (cp >= 0x202A && cp <= 0x202E) ||
        (cp >= 0x2061 && cp <= 0x2064) ||
        (cp >= 0x2066 && cp <= 0x2069) ||
        cp == 0xFEFF;
  }

  List<DetectedInvisibleHit> _scanInvisible(String text) {
    final hits = <DetectedInvisibleHit>[];
    final matchedIndices = <int>{};

    for (final rule in lexicon.invisible) {
      final matches = rule.regex.allMatches(text);
      var count = 0;
      for (final m in matches) {
        count++;
        for (var i = m.start; i < m.end; i++) {
          matchedIndices.add(i);
        }
      }
      if (count > 0) {
        hits.add(
          DetectedInvisibleHit(
            codePointSpec: rule.cpSpec,
            name: rule.name,
            count: count,
            action: rule.action,
          ),
        );
      }
    }

    // Detect any unlisted invisible format characters.
    var extraCount = 0;
    var index = 0;
    for (final rune in text.runes) {
      final unitLen = rune > 0xFFFF ? 2 : 1;
      if (!matchedIndices.contains(index) &&
          isExtraInvisibleFormatCodePoint(rune)) {
        extraCount++;
      }
      index += unitLen;
    }
    if (extraCount > 0) {
      hits.add(
        DetectedInvisibleHit(
          codePointSpec: 'Cf',
          name: 'Other invisible format chars',
          count: extraCount,
          action: InvisibleCharAction.delete,
        ),
      );
    }

    return List<DetectedInvisibleHit>.unmodifiable(hits);
  }

  List<DetectedTypographicHit> _scanTypographic(String scanText) {
    final hits = <DetectedTypographicHit>[];
    for (final rule in lexicon.typographic) {
      if (rule.from.isEmpty) continue;
      final count = rule.from.allMatches(scanText).length;
      if (count > 0) {
        hits.add(
          DetectedTypographicHit(
            id: rule.id,
            symbol: rule.from,
            name: rule.name,
            replacement: rule.to.trim().isEmpty ? 'space' : rule.to,
            count: count,
            isEmDash: rule.isEmDash,
            isCurlyQuote: rule.isCurlyQuote,
          ),
        );
      }
    }
    return List<DetectedTypographicHit>.unmodifiable(hits);
  }

  List<DetectedSlopHit> _scanSlop(String scanText) {
    // Mask matched spans longest-first so "delve into" is not double-counted as "delve".
    var working = scanText;
    final counts = <String, DetectedSlopHit>{};

    for (final rule in lexicon.sortedTerms) {
      final matches = rule.regex.allMatches(working).toList(growable: false);
      if (matches.isEmpty) continue;
      counts[rule.normalizedKey] = DetectedSlopHit(
        find: rule.find,
        replace: rule.replace,
        normalizedKey: rule.normalizedKey,
        count: matches.length,
        family: rule.family,
      );
      working = working.replaceAllMapped(
        rule.regex,
        (m) => ' ' * m.group(0)!.length,
      );
    }

    final hits = counts.values.toList()
      ..sort((a, b) => b.count.compareTo(a.count));
    return List<DetectedSlopHit>.unmodifiable(hits);
  }

  List<DetectedStructureFlag> _scanStructures(String rawText, String scanText) {
    final flags = <DetectedStructureFlag>[];
    for (final rule in lexicon.structures) {
      final regex = rule.regex;
      if (regex == null) continue;
      final target = rule.id == 'hype-emoji' || rule.id == 'hashtag-wall'
          ? rawText
          : scanText;
      final matches = regex.allMatches(target).toList(growable: false);
      if (matches.isEmpty) continue;
      final sample = matches.first.group(0)?.trim();
      flags.add(
        DetectedStructureFlag(
          id: rule.id,
          name: rule.name,
          count: matches.length,
          fix: rule.fix,
          excerpt: sample != null && sample.length > 64
              ? '${sample.substring(0, 61)}...'
              : sample,
        ),
      );
    }

    // Flag scattered hashtag walls (> 5 hashtags anywhere in the draft).
    final hasConsecutiveWall = flags.any((f) => f.id == 'hashtag-wall');
    if (!hasConsecutiveWall) {
      final tagCount = _hashtagRegex.allMatches(rawText).length;
      if (tagCount > 5) {
        flags.add(
          DetectedStructureFlag(
            id: 'hashtag-wall-total',
            name: 'Hashtag wall ($tagCount tags)',
            count: tagCount,
            fix: 'Trim down to 3 to 5 focused hashtags.',
          ),
        );
      }
    }

    // Uniform sentence length check.
    final sentenceLens = _sentenceLengths(scanText);
    if (sentenceLens.length >= 4) {
      final cv = _coefficientOfVariation(sentenceLens);
      if (cv < 0.34) {
        flags.add(
          DetectedStructureFlag(
            id: 'uniform-sentences',
            name: 'Uniform sentence lengths (${cv.toStringAsFixed(2)})',
            count: sentenceLens.length,
            fix: 'Split one sentence short and let another run longer.',
          ),
        );
      }
    }

    // Uniform bullet length check.
    final bulletLens = _bulletLineRegex
        .allMatches(scanText)
        .map((m) => _countWords(m.group(1) ?? ''))
        .where((n) => n > 0)
        .toList(growable: false);
    if (bulletLens.length >= 3) {
      final stdev = _populationStdDev(bulletLens);
      if (stdev < 1.6) {
        flags.add(
          DetectedStructureFlag(
            id: 'uniform-bullets',
            name: 'Uniform bullet rhythm',
            count: bulletLens.length,
            fix: 'Vary bullet lengths so each point feels spoken, not templated.',
          ),
        );
      }
    }

    return List<DetectedStructureFlag>.unmodifiable(flags);
  }

  HumanCheckResult _checkBurstiness(String scanText) {
    final lens = _sentenceLengths(scanText);
    if (lens.length < 4) {
      return const HumanCheckResult(
        id: HumanCheckId.burstiness,
        score: 65,
        detail: 'Write 4+ sentences to measure pacing.',
        tip: 'Mix a short punchy line with a longer explanation.',
      );
    }

    final cv = _coefficientOfVariation(lens);
    final score = _scale(cv, human: 0.68, machine: 0.20);
    return HumanCheckResult(
      id: HumanCheckId.burstiness,
      score: score,
      detail:
          'Variation ${cv.toStringAsFixed(2)} across ${lens.length} sentences',
      tip: 'Break an even paragraph with a 4-word line or a longer thought.',
    );
  }

  HumanCheckResult _checkSpecificity(
    String scanText, {
    required int wordCount,
    required bool relaxSpecificity,
  }) {
    if (wordCount < 20) {
      return HumanCheckResult(
        id: HumanCheckId.specificity,
        score: relaxSpecificity ? 78 : 62,
        detail: relaxSpecificity
            ? 'Short draft. Grounding details help as you write.'
            : 'Short draft. Add concrete details as you go.',
        tip: relaxSpecificity
            ? 'Keep grounding the scene with a moment, place, or quote.'
            : 'Add a number, name, date, or real example.',
        isRelaxed: relaxSpecificity,
      );
    }

    final numbers = _numberRegex.allMatches(scanText).length;
    final properNouns = _properNounRegex
        .allMatches(scanText)
        .map((m) => m.group(0)!)
        .toSet()
        .length;
    final narrativeCues = relaxSpecificity
        ? _narrativeMarkerRegex.allMatches(scanText).length
        : 0;
    final totalMarkers = numbers + properNouns + narrativeCues;
    final density = totalMarkers * 100 / wordCount;

    if (relaxSpecificity) {
      // Soft-weighted by default so personal narrative posts aren't punished for lacking stats.
      final relaxedScore = _clamp(68 + (density / 4.0) * 32);
      return HumanCheckResult(
        id: HumanCheckId.specificity,
        score: relaxedScore,
        detail:
            '$totalMarkers detail marker${totalMarkers == 1 ? '' : 's'} '
            '(${density.toStringAsFixed(1)}/100w)',
        tip: 'One concrete moment, name, or number helps most.',
        isRelaxed: true,
      );
    }

    final score = _scale(density, human: 6.0, machine: 0.4);
    return HumanCheckResult(
      id: HumanCheckId.specificity,
      score: score,
      detail:
          '$totalMarkers concrete marker${totalMarkers == 1 ? '' : 's'} '
          '(${density.toStringAsFixed(1)} per 100 words)',
      tip: 'Replace abstract claims with one real metric, timeframe, or name.',
    );
  }

  HumanCheckResult _checkSlopDensity(
    List<DetectedSlopHit> hits, {
    required int wordCount,
  }) {
    if (wordCount == 0) {
      return const HumanCheckResult(
        id: HumanCheckId.slopDensity,
        score: 100,
        detail: 'No clichés detected yet.',
        tip: 'Keep plain, everyday phrasing.',
      );
    }
    final total = hits.fold<int>(0, (sum, h) => sum + h.count);
    final density = total * 100 / wordCount;
    final score = _scale(density, human: 0.0, machine: 4.5);
    return HumanCheckResult(
      id: HumanCheckId.slopDensity,
      score: score,
      detail: total == 0
          ? '0 cliché terms found'
          : '$total stock term${total == 1 ? '' : 's'} (${density.toStringAsFixed(1)}/100w)',
      tip: 'Swap flagged stock words for plain verbs and direct phrases.',
    );
  }

  HumanCheckResult _checkFingerprint(
    String text, {
    required List<DetectedInvisibleHit> invisibleHits,
    required List<DetectedTypographicHit> typographicHits,
  }) {
    final invisibleCount = invisibleHits
        .where((h) => h.action == InvisibleCharAction.delete)
        .fold<int>(0, (sum, h) => sum + h.count);
    final spaceCount = invisibleHits
        .where((h) => h.action == InvisibleCharAction.space)
        .fold<int>(0, (sum, h) => sum + h.count);
    final emDashes = typographicHits
        .where((h) => h.isEmDash)
        .fold<int>(0, (sum, h) => sum + h.count);
    final curlyQuotes = typographicHits
        .where((h) => h.isCurlyQuote)
        .fold<int>(0, (sum, h) => sum + h.count);

    // Invisible chars & abnormal spaces dominate. Natural em-dashes and curly
    // quotes only apply a gentle nudge past normal usage so human punctuation
    // is never unfairly crushed.
    final emPenalty = math.max(0, emDashes - 1) * 0.6;
    final curlyPenalty = curlyQuotes * 0.2;
    final weighted =
        invisibleCount * 6.0 + spaceCount * 3.0 + emPenalty + curlyPenalty;
    final per1k = weighted * 1000 / math.max(text.length, 200);
    final score = _scale(per1k, human: 0.0, machine: 14.0);

    final parts = <String>[];
    if (invisibleCount > 0) parts.add('$invisibleCount invisible');
    if (spaceCount > 0) parts.add('$spaceCount hard space');
    if (emDashes > 0) parts.add('$emDashes em dash');
    if (curlyQuotes > 0) parts.add('$curlyQuotes curly quote');

    return HumanCheckResult(
      id: HumanCheckId.fingerprint,
      score: score,
      detail: parts.isEmpty
          ? 'Zero invisible watermark characters'
          : parts.join(', '),
      tip: 'Run Clean & humanize to strip invisible copy-paste markers.',
    );
  }

  HumanCheckResult _checkVoice(
    String scanText, {
    required int wordCount,
    required List<DetectedStructureFlag> structureFlags,
  }) {
    if (wordCount < 20) {
      return const HumanCheckResult(
        id: HumanCheckId.voice,
        score: 65,
        detail: 'Short draft. Keep writing in your natural voice.',
        tip: 'Use contractions and speak directly to the reader.',
      );
    }

    final contractions = _contractionRegex.allMatches(scanText).length;
    final pronouns = _pronounRegex.allMatches(scanText).length;
    final per100 = 100 / wordCount;
    final contractionDensity = contractions * per100;
    final pronounDensity = pronouns * per100;

    final hardTells = structureFlags
        .where((f) => f.id != 'uniform-sentences' && f.id != 'uniform-bullets')
        .fold<int>(0, (sum, f) => sum + f.count);
    final hasUniformBullets = structureFlags.any(
      (f) => f.id == 'uniform-bullets',
    );

    var score =
        _scale(contractionDensity, human: 2.8, machine: 0.0) * 0.35 +
        _scale(pronounDensity, human: 7.5, machine: 1.0) * 0.35 +
        _clamp(100 - hardTells * 22) * 0.30;
    if (hasUniformBullets) {
      score -= 10;
    }

    return HumanCheckResult(
      id: HumanCheckId.voice,
      score: _clamp(score),
      detail:
          '${contractionDensity.toStringAsFixed(1)} contractions, '
          '${pronounDensity.toStringAsFixed(1)} personal/100w, '
          '$hardTells structural tell${hardTells == 1 ? '' : 's'}',
      tip: 'Read it out loud. Use contractions and trim staged reveals.',
    );
  }

  List<int> _sentenceLengths(String text) {
    final lens = <int>[];
    for (final match in _sentenceRegex.allMatches(text)) {
      final segment = match.group(0) ?? '';
      final count = _countWords(segment);
      if (count > 2) lens.add(count);
    }
    return lens;
  }

  int _countWords(String text) => _wordRegex.allMatches(text).length;

  double _coefficientOfVariation(List<int> values) {
    if (values.isEmpty) return 0;
    final mean = values.reduce((a, b) => a + b) / values.length;
    if (mean == 0) return 0;
    return _populationStdDev(values) / mean;
  }

  double _populationStdDev(List<int> values) {
    if (values.isEmpty) return 0;
    final mean = values.reduce((a, b) => a + b) / values.length;
    var varianceSum = 0.0;
    for (final n in values) {
      final d = n - mean;
      varianceSum += d * d;
    }
    return math.sqrt(varianceSum / values.length);
  }

  double _scale(
    double value, {
    required double human,
    required double machine,
  }) {
    if (human == machine) return 50;
    return _clamp((value - machine) / (human - machine) * 100);
  }

  double _clamp(double value) => value.clamp(0.0, 100.0);
}
