import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Action applied to an invisible Unicode character class.
enum InvisibleCharAction {
  delete,
  space;

  static InvisibleCharAction fromJson(String? raw) {
    return raw == 'space'
        ? InvisibleCharAction.space
        : InvisibleCharAction.delete;
  }
}

/// Rule matching an invisible Unicode watermark or formatting code point range.
@immutable
class InvisibleCharRule {
  InvisibleCharRule({
    required this.cpSpec,
    required this.name,
    required this.action,
    required this.startCodePoint,
    required this.endCodePoint,
  }) : regex = _buildRegex(startCodePoint, endCodePoint);

  factory InvisibleCharRule.fromMap(Map<String, dynamic> map) {
    final spec = (map['cp'] as String? ?? '').trim();
    final (start, end) = _parseCodePointSpec(spec);
    return InvisibleCharRule(
      cpSpec: spec,
      name: (map['name'] as String? ?? spec).trim(),
      action: InvisibleCharAction.fromJson(map['action'] as String?),
      startCodePoint: start,
      endCodePoint: end,
    );
  }

  final String cpSpec;
  final String name;
  final InvisibleCharAction action;
  final int startCodePoint;
  final int endCodePoint;
  final RegExp regex;

  bool matchesCodePoint(int cp) => cp >= startCodePoint && cp <= endCodePoint;

  static (int, int) _parseCodePointSpec(String spec) {
    final clean = spec.toUpperCase().replaceAll('U+', '');
    if (clean.contains('-')) {
      final parts = clean.split('-');
      final start = int.parse(parts[0].trim(), radix: 16);
      final end = int.parse(parts[1].trim(), radix: 16);
      return (start, end);
    }
    final cp = int.parse(clean, radix: 16);
    return (cp, cp);
  }

  static RegExp _buildRegex(int start, int end) {
    if (start == end) {
      return RegExp('\\u{${start.toRadixString(16)}}', unicode: true);
    }
    return RegExp(
      '[\\u{${start.toRadixString(16)}}-\\u{${end.toRadixString(16)}}]',
      unicode: true,
    );
  }
}

/// Rule for optional typographic normalization (never forced silently).
@immutable
class TypographicRule {
  const TypographicRule({
    required this.id,
    required this.from,
    required this.name,
    required this.to,
  });

  factory TypographicRule.fromMap(Map<String, dynamic> map) {
    return TypographicRule(
      id: (map['id'] as String? ?? '').trim(),
      from: map['from'] as String? ?? '',
      name: (map['name'] as String? ?? '').trim(),
      to: map['to'] as String? ?? '',
    );
  }

  final String id;
  final String from;
  final String name;
  final String to;

  bool get isEmDash => id == 'em_dash' || from == '\u2014';

  bool get isCurlyQuote =>
      id == 'left_single_quote' ||
      id == 'right_single_quote' ||
      id == 'left_double_quote' ||
      id == 'right_double_quote';
}

/// Plain-English replacement entry for an overused AI word or phrase.
@immutable
class SlopTermRule {
  SlopTermRule({
    required this.find,
    required this.replace,
    required this.family,
  }) : normalizedKey = find.trim().toLowerCase(),
       regex = _buildWordBoundaryRegex(find.trim());

  factory SlopTermRule.fromMap(Map<String, dynamic> map) {
    return SlopTermRule(
      find: (map['find'] as String? ?? '').trim(),
      replace: (map['replace'] as String? ?? '').trim(),
      family: (map['family'] as String? ?? 'general').trim(),
    );
  }

  final String find;
  final String replace;
  final String family;
  final String normalizedKey;
  final RegExp regex;

  static RegExp _buildWordBoundaryRegex(String find) {
    final escaped = RegExp.escape(find).replaceAll(r'\ ', r'\s+');
    // Use lookarounds instead of \b so phrases ending in `?` or punctuation match.
    final startsWithWord =
        find.isNotEmpty && RegExp(r'[A-Za-z0-9]').hasMatch(find[0]);
    final endsWithWord =
        find.isNotEmpty &&
        RegExp(r'[A-Za-z0-9]').hasMatch(find[find.length - 1]);
    final prefix = startsWithWord ? r'(?<![A-Za-z0-9])' : '';
    final suffix = endsWithWord ? r'(?![A-Za-z0-9])' : '';
    return RegExp('$prefix$escaped$suffix', caseSensitive: false);
  }
}

/// Structural tell rule flagged for human review rather than auto-rewritten.
@immutable
class StructureRule {
  StructureRule({
    required this.id,
    required this.pattern,
    required this.name,
    required this.fix,
    this.caseInsensitive = true,
    this.multiLine = false,
    this.unicode = false,
  }) : regex = _tryCompile(
         pattern,
         caseInsensitive: caseInsensitive,
         multiLine: multiLine,
         unicode: unicode,
       );

  factory StructureRule.fromMap(Map<String, dynamic> map) {
    return StructureRule(
      id: (map['id'] as String? ?? '').trim(),
      pattern: map['regex'] as String? ?? '',
      name: (map['name'] as String? ?? '').trim(),
      fix: (map['fix'] as String? ?? '').trim(),
      caseInsensitive: map['caseInsensitive'] as bool? ?? true,
      multiLine: map['multiLine'] as bool? ?? false,
      unicode: map['unicode'] as bool? ?? false,
    );
  }

  final String id;
  final String pattern;
  final String name;
  final String fix;
  final bool caseInsensitive;
  final bool multiLine;
  final bool unicode;
  final RegExp? regex;

  static RegExp? _tryCompile(
    String pattern, {
    required bool caseInsensitive,
    required bool multiLine,
    required bool unicode,
  }) {
    if (pattern.isEmpty) return null;
    try {
      return RegExp(
        pattern,
        caseSensitive: !caseInsensitive,
        multiLine: multiLine,
        unicode: unicode,
      );
    } on FormatException {
      return null;
    }
  }
}

/// Compiled, immutable in-memory lexicon loaded from `assets/data/slop_lexicon.json`.
@immutable
class SlopLexicon {
  SlopLexicon({
    required this.version,
    required this.invisible,
    required this.typographic,
    required this.words,
    required this.phrases,
    required this.structures,
  }) : sortedTerms = List<SlopTermRule>.unmodifiable(
         ([...phrases, ...words]
           ..sort((a, b) => b.find.length.compareTo(a.find.length))),
       );

  factory SlopLexicon.fromJson(String jsonString) {
    final decoded = jsonDecode(jsonString) as Map<String, dynamic>;
    return SlopLexicon.fromMap(decoded);
  }

  factory SlopLexicon.fromMap(Map<String, dynamic> map) {
    List<T> parseList<T>(String key, T Function(Map<String, dynamic>) builder) {
      final raw = map[key];
      if (raw is! List) return const [];
      return List<T>.unmodifiable(
        raw.whereType<Map<String, dynamic>>().map(builder),
      );
    }

    return SlopLexicon(
      version: (map['version'] as String? ?? '1.0').trim(),
      invisible: parseList('invisible', InvisibleCharRule.fromMap),
      typographic: parseList('typographic', TypographicRule.fromMap),
      words: parseList('words', SlopTermRule.fromMap),
      phrases: parseList('phrases', SlopTermRule.fromMap),
      structures: parseList('structures', StructureRule.fromMap),
    );
  }

  final String version;
  final List<InvisibleCharRule> invisible;
  final List<TypographicRule> typographic;
  final List<SlopTermRule> words;
  final List<SlopTermRule> phrases;
  final List<StructureRule> structures;

  /// All words and phrases sorted longest-first so multi-word phrases win.
  final List<SlopTermRule> sortedTerms;

  int get totalTermCount => words.length + phrases.length;
}
