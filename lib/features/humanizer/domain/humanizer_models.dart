import 'package:flutter/foundation.dart';

import 'slop_lexicon.dart';

/// Identifiers for the 5 offline heuristic checks.
enum HumanCheckId {
  burstiness('Burstiness'),
  specificity('Specificity'),
  slopDensity('Slop density'),
  fingerprint('Fingerprint'),
  voice('Voice');

  const HumanCheckId(this.label);

  final String label;
}

/// Overall category derived from the weighted Human Score.
enum HumanVerdict {
  natural('Natural'),
  review('Review'),
  aiHeavy('AI-Heavy');

  const HumanVerdict(this.label);

  final String label;

  static HumanVerdict fromScore(double score) {
    if (score >= 80) return HumanVerdict.natural;
    if (score >= 55) return HumanVerdict.review;
    return HumanVerdict.aiHeavy;
  }
}

/// Individual check result scored from 0 (machine-like) to 100 (human-like).
@immutable
class HumanCheckResult {
  const HumanCheckResult({
    required this.id,
    required this.score,
    required this.detail,
    required this.tip,
    this.isRelaxed = false,
  });

  final HumanCheckId id;
  final double score;
  final String detail;
  final String tip;
  final bool isRelaxed;

  int get roundedScore => score.round().clamp(0, 100);
}

/// Counted occurrence of an invisible watermark/format character class.
@immutable
class DetectedInvisibleHit {
  const DetectedInvisibleHit({
    required this.codePointSpec,
    required this.name,
    required this.count,
    required this.action,
  });

  final String codePointSpec;
  final String name;
  final int count;
  final InvisibleCharAction action;
}

/// Counted occurrence of an AI cliché term or phrase.
@immutable
class DetectedSlopHit {
  const DetectedSlopHit({
    required this.find,
    required this.replace,
    required this.normalizedKey,
    required this.count,
    required this.family,
  });

  final String find;
  final String replace;
  final String normalizedKey;
  final int count;
  final String family;
}

/// Counted occurrence of optional typographic punctuation.
@immutable
class DetectedTypographicHit {
  const DetectedTypographicHit({
    required this.id,
    required this.symbol,
    required this.name,
    required this.replacement,
    required this.count,
    required this.isEmDash,
    required this.isCurlyQuote,
  });

  final String id;
  final String symbol;
  final String name;
  final String replacement;
  final int count;
  final bool isEmDash;
  final bool isCurlyQuote;
}

/// Flagged structural AI tell for manual human revision.
@immutable
class DetectedStructureFlag {
  const DetectedStructureFlag({
    required this.id,
    required this.name,
    required this.count,
    required this.fix,
    this.excerpt,
  });

  final String id;
  final String name;
  final int count;
  final String fix;
  final String? excerpt;
}

/// Complete offline 5-check report for a draft.
@immutable
class HumanScoreReport {
  const HumanScoreReport({
    required this.checks,
    required this.overallScore,
    required this.verdict,
    required this.weakestCheck,
    required this.invisibleHits,
    required this.slopHits,
    required this.typographicHits,
    required this.structureFlags,
    required this.unresolvedPlaceholders,
    required this.isSpecificityRelaxed,
    required this.wordCount,
    required this.charCount,
    required this.elapsedMicros,
  });

  final List<HumanCheckResult> checks;
  final double overallScore;
  final HumanVerdict verdict;
  final HumanCheckResult weakestCheck;
  final List<DetectedInvisibleHit> invisibleHits;
  final List<DetectedSlopHit> slopHits;
  final List<DetectedTypographicHit> typographicHits;
  final List<DetectedStructureFlag> structureFlags;
  final List<String> unresolvedPlaceholders;
  final bool isSpecificityRelaxed;
  final int wordCount;
  final int charCount;
  final int elapsedMicros;

  int get roundedScore => overallScore.round().clamp(0, 100);

  int get totalInvisibleCount =>
      invisibleHits.fold<int>(0, (sum, hit) => sum + hit.count);

  int get totalSlopCount =>
      slopHits.fold<int>(0, (sum, hit) => sum + hit.count);

  int get emDashCount => typographicHits
      .where((h) => h.isEmDash)
      .fold<int>(0, (sum, h) => sum + h.count);

  int get curlyQuoteCount => typographicHits
      .where((h) => h.isCurlyQuote)
      .fold<int>(0, (sum, h) => sum + h.count);

  HumanCheckResult checkById(HumanCheckId id) {
    return checks.firstWhere((c) => c.id == id);
  }
}

/// Opt-in cleaning options. Natural human punctuation is never overwritten
/// unless the user explicitly turns on the corresponding toggle.
@immutable
class HumanizeOptions {
  const HumanizeOptions({
    this.stripInvisible = true,
    this.cleanSlop = true,
    this.replaceEmDashes = false,
    this.replaceCurlyQuotes = false,
    this.normalizeOtherTypography = false,
    this.excludedTerms = const <String>{},
  });

  final bool stripInvisible;
  final bool cleanSlop;
  final bool replaceEmDashes;
  final bool replaceCurlyQuotes;
  final bool normalizeOtherTypography;
  final Set<String> excludedTerms;

  HumanizeOptions copyWith({
    bool? stripInvisible,
    bool? cleanSlop,
    bool? replaceEmDashes,
    bool? replaceCurlyQuotes,
    bool? normalizeOtherTypography,
    Set<String>? excludedTerms,
  }) {
    return HumanizeOptions(
      stripInvisible: stripInvisible ?? this.stripInvisible,
      cleanSlop: cleanSlop ?? this.cleanSlop,
      replaceEmDashes: replaceEmDashes ?? this.replaceEmDashes,
      replaceCurlyQuotes: replaceCurlyQuotes ?? this.replaceCurlyQuotes,
      normalizeOtherTypography:
          normalizeOtherTypography ?? this.normalizeOtherTypography,
      excludedTerms: excludedTerms ?? this.excludedTerms,
    );
  }
}

/// Result returned after running `OfflineHumanizerService.humanize`.
@immutable
class HumanizeResult {
  const HumanizeResult({
    required this.cleanedText,
    required this.invisibleRemoved,
    required this.slopReplaced,
    required this.typographyReplaced,
    required this.beforeReport,
    required this.afterReport,
  });

  final String cleanedText;
  final int invisibleRemoved;
  final int slopReplaced;
  final int typographyReplaced;
  final HumanScoreReport beforeReport;
  final HumanScoreReport afterReport;

  int get beforeRounded => beforeReport.roundedScore;
  int get afterRounded => afterReport.roundedScore;
  int get deltaRounded => afterRounded - beforeRounded;

  bool get madeChanges =>
      invisibleRemoved > 0 || slopReplaced > 0 || typographyReplaced > 0;
}
