import 'ai_models.dart';

/// Shared creator voice modes used across Squidkit's drafting tools (Phases 4-8).
enum CreatorMode {
  cleanTechnical(
    storageKey: 'clean_technical',
    label: 'Clean technical',
    directive: 'Mode: clean technical. Favor engineering clarity, explicit trade-offs, grounded reasoning, and direct structure without marketing gloss.',
  ),
  storyteller(
    storageKey: 'storyteller',
    label: 'Storyteller',
    directive: 'Mode: storyteller. Open with one concrete moment, keep honest tension, and end with a single practical lesson.',
  ),
  careerLearning(
    storageKey: 'career_learning',
    label: 'Career & learning',
    directive: 'Mode: career and learning. Share real lessons, mistakes, and repeatable habits with humble, grounded clarity.',
  ),
  founderB2b(
    storageKey: 'founder_b2b',
    label: 'Founder & B2B',
    directive: 'Mode: founder and B2B. Focus on buyer reality, operating lessons, sharp positioning, and calm commercial credibility.',
  );

  const CreatorMode({
    required this.storageKey,
    required this.label,
    required this.directive,
  });

  final String storageKey;
  final String label;
  final String directive;

  static CreatorMode fromStorageKey(String? raw) {
    for (final mode in values) {
      if (mode.storageKey == raw) return mode;
    }
    return CreatorMode.cleanTechnical;
  }
}

/// Compact shared prompt-assembly helper (~150-220 words max system overhead)
/// so fast and free-tier models stay crisp, truthful, and human.
abstract final class AiPromptGuardrails {
  static const int defaultMaxSystemWords = 220;

  static const String _coreRole =
      'You are Squidkit, a concise LinkedIn writing partner. '
      'Write plain, natural, human prose that reads like an experienced practitioner talking to peers.';

  static const String _antiFabrication =
      'Anti-fabrication rule: never invent metrics, percentages, revenue, dates, '
      'timelines, client names, job titles, quotes, or outcomes. '
      'Whenever a specific fact is missing from the user notes, insert '
      '{{your number}} or {{your detail}} instead of guessing.';

  static const String _antiSlop =
      'Human phrasing rule: avoid AI slop and hype filler such as delve, tapestry, '
      'game-changer, unlock, synergy, seamless, elevate, leverage, realm, testament, '
      'and let\'s dive in. Skip throat-clearing intros, fake urgency, excessive '
      'em-dashes, hashtag spam, and emojis. Prefer active verbs, concrete nouns, '
      'short varied sentences, and honest nuance.';

  static const String _structureRule =
      'Keep drafts scannable with clean spacing. Preserve every exact fact the '
      'user gave without inflating claims.';

  /// Assembles a compact guardrail system prompt bounded by [maxSystemWords].
  static String buildSystemPrompt({
    CreatorMode mode = CreatorMode.cleanTechnical,
    String? voiceDnaSummary,
    String? taskInstruction,
    int maxSystemWords = defaultMaxSystemWords,
  }) {
    final segments = <String>[
      _coreRole,
      _antiFabrication,
      _antiSlop,
      _structureRule,
      mode.directive,
    ];

    final cleanedTask = _collapseWhitespace(taskInstruction);
    if (cleanedTask.isNotEmpty) {
      final remainingAfterBase = maxSystemWords - _countSegments(segments);
      if (remainingAfterBase > 4) {
        final taskBudget = remainingAfterBase.clamp(1, 32);
        segments.add('Task: ${_truncateWords(cleanedTask, taskBudget)}');
      }
    }

    final cleanedVoice = _collapseWhitespace(voiceDnaSummary);
    if (cleanedVoice.isNotEmpty) {
      final remaining = maxSystemWords - _countSegments(segments) - 2;
      if (remaining >= 4) {
        segments.add('Voice DNA: ${_truncateWords(cleanedVoice, remaining)}');
      }
    }

    final combined = segments.join('\n');
    return _truncateWords(combined, maxSystemWords);
  }

  /// Wraps user input and guardrails into a unified [AiCompletionRequest].
  static AiCompletionRequest assembleRequest({
    required String userPrompt,
    CreatorMode mode = CreatorMode.cleanTechnical,
    String? voiceDnaSummary,
    String? taskInstruction,
    List<AiMessage> history = const [],
    double temperature = 0.7,
    int maxOutputTokens = 1024,
    AiProvider? preferredProvider,
    int maxSystemWords = defaultMaxSystemWords,
  }) {
    final systemPrompt = buildSystemPrompt(
      mode: mode,
      voiceDnaSummary: voiceDnaSummary,
      taskInstruction: taskInstruction,
      maxSystemWords: maxSystemWords,
    );

    return AiCompletionRequest(
      systemPrompt: systemPrompt,
      messages: [
        ...history,
        AiMessage(role: AiMessageRole.user, content: userPrompt.trim()),
      ],
      temperature: temperature,
      maxOutputTokens: maxOutputTokens,
      preferredProvider: preferredProvider,
      metadata: {'creator_mode': mode.storageKey},
    );
  }

  /// Counts whitespace-separated tokens/words cleanly.
  static int wordCount(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 0;
    return trimmed.split(RegExp(r'\s+')).length;
  }

  static int _countSegments(List<String> segments) {
    var total = 0;
    for (final segment in segments) {
      total += wordCount(segment);
    }
    return total;
  }

  static String _collapseWhitespace(String? raw) {
    if (raw == null) return '';
    return raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  }

  static String _truncateWords(String text, int maxWords) {
    if (maxWords <= 0) return '';
    final words = text
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.length <= maxWords) return text;
    final clipped = words.take(maxWords).join(' ');
    return clipped.endsWith('.') ? clipped : '$clipped.';
  }
}
