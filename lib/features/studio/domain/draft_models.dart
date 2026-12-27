import 'dart:convert';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/liquid_tokens.dart';
import '../../../core/database/app_database.dart';

/// Lifecycle status of a local LinkedIn draft.
enum DraftStatus {
  idea('idea', 'Idea', LucideIcons.lightbulb),
  draft('draft', 'Draft', LucideIcons.penLine),
  ready('ready', 'Ready', LucideIcons.circleCheck),
  published('published', 'Published', LucideIcons.send);

  const DraftStatus(this.storageKey, this.label, this.icon);

  final String storageKey;
  final String label;
  final IconData icon;

  static DraftStatus fromStorageKey(String? key) {
    for (final value in values) {
      if (value.storageKey == key) return value;
    }
    return DraftStatus.draft;
  }
}

/// Attachment kind persisted on a draft (LinkedIn supports photos OR a PDF).
enum DraftMediaType {
  none('none'),
  images('images'),
  pdf('pdf');

  const DraftMediaType(this.storageKey);

  final String storageKey;

  static DraftMediaType fromStorageKey(String? key) {
    for (final value in values) {
      if (value.storageKey == key) return value;
    }
    return DraftMediaType.none;
  }
}

/// Filter chips shown on Studio Home.
enum DraftFilter {
  all('All'),
  drafts('Drafts'),
  ready('Ready'),
  pinned('Pinned');

  const DraftFilter(this.label);

  final String label;
}

/// Immutable draft model decoupled from Drift row types.
@immutable
class DraftModel {
  const DraftModel({
    required this.id,
    required this.title,
    required this.body,
    required this.status,
    required this.tags,
    required this.scheduledAt,
    required this.humanScore,
    required this.wordCount,
    required this.charCount,
    required this.isPinned,
    required this.mediaType,
    required this.mediaPaths,
    required this.pdfTitle,
    required this.createdAt,
    required this.updatedAt,
  });

  factory DraftModel.fromRow(DraftRow row) {
    var parsedTags = const <String>[];
    try {
      final decoded = jsonDecode(row.tagsJson);
      if (decoded is List) {
        parsedTags = decoded.whereType<String>().toList(growable: false);
      }
    } on FormatException {
      parsedTags = const <String>[];
    }

    var parsedPaths = const <String>[];
    try {
      final decoded = jsonDecode(row.mediaPathsJson);
      if (decoded is List) {
        parsedPaths = decoded
            .whereType<String>()
            .where((p) => p.trim().isNotEmpty)
            .toList(growable: false);
      }
    } on FormatException {
      parsedPaths = const <String>[];
    }

    return DraftModel(
      id: row.id,
      title: row.title,
      body: row.body,
      status: DraftStatus.fromStorageKey(row.status),
      tags: parsedTags,
      scheduledAt: row.scheduledAt,
      humanScore: row.humanScore,
      wordCount: row.wordCount,
      charCount: row.charCount,
      isPinned: row.isPinned,
      mediaType: DraftMediaType.fromStorageKey(row.mediaType),
      mediaPaths: parsedPaths,
      pdfTitle: row.pdfTitle,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  final String id;
  final String title;
  final String body;
  final DraftStatus status;
  final List<String> tags;
  final DateTime? scheduledAt;
  final double? humanScore;
  final int wordCount;
  final int charCount;
  final bool isPinned;
  final DraftMediaType mediaType;
  final List<String> mediaPaths;
  final String? pdfTitle;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get hasMedia =>
      mediaType != DraftMediaType.none && mediaPaths.isNotEmpty;

  /// First non-empty line (or saved title / fallback) for crisp Studio cards.
  String get openingHook {
    for (final line in body.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isNotEmpty) return trimmed;
    }
    final cleanTitle = title.trim();
    if (cleanTitle.isNotEmpty) return cleanTitle;
    if (mediaType == DraftMediaType.pdf &&
        (pdfTitle?.trim().isNotEmpty ?? false)) {
      return pdfTitle!.trim();
    }
    return 'Untitled draft';
  }

  /// Body excerpt skipping the opening line used as the card hook.
  String get bodyPreview {
    final nonEmpty = body
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
    if (nonEmpty.isEmpty) {
      return hasMedia
          ? (mediaType == DraftMediaType.pdf
                ? 'PDF document attached'
                : '${mediaPaths.length} photo${mediaPaths.length == 1 ? '' : 's'} attached')
          : 'Tap to start writing...';
    }
    if (nonEmpty.length == 1) return '';
    return nonEmpty.skip(1).join(' ');
  }

  bool get isEmptyDraft =>
      title.trim().isEmpty && body.trim().isEmpty && !hasMedia;

  /// Concise relative timestamp for Studio cards.
  String relativeUpdatedLabel(DateTime now) {
    final diff = now.difference(updatedAt);
    if (diff.inSeconds < 45) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[updatedAt.month - 1]} ${updatedAt.day}';
  }

  /// Ultra-compact relative time (`now`, `2m`, `1h`, `1d`) for dense Studio rows.
  String shortRelativeUpdatedLabel(DateTime now) {
    final diff = now.difference(updatedAt);
    if (diff.inSeconds < 45) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[updatedAt.month - 1]} ${updatedAt.day}';
  }
}

/// Snapshot row for Draft Version History drawer.
@immutable
class DraftVersionModel {
  const DraftVersionModel({
    required this.id,
    required this.draftId,
    required this.title,
    required this.body,
    required this.humanScore,
    required this.wordCount,
    required this.charCount,
    required this.note,
    required this.createdAt,
  });

  factory DraftVersionModel.fromRow(DraftVersionRow row) {
    return DraftVersionModel(
      id: row.id,
      draftId: row.draftId,
      title: row.title,
      body: row.body,
      humanScore: row.humanScore,
      wordCount: row.wordCount,
      charCount: row.charCount,
      note: row.note,
      createdAt: row.createdAt,
    );
  }

  final String id;
  final String draftId;
  final String title;
  final String body;
  final double? humanScore;
  final int wordCount;
  final int charCount;
  final String note;
  final DateTime createdAt;

  String get excerpt {
    final line = body
        .split('\n')
        .map((l) => l.trim())
        .firstWhere((l) => l.isNotEmpty, orElse: () => '');
    if (line.isEmpty) return '(Empty draft)';
    return line;
  }
}

/// Local profile identity shown on the static LinkedIn Feed Preview card.
@immutable
class PreviewProfileModel {
  const PreviewProfileModel({
    this.displayName = '',
    this.headline = '',
    this.photoUrl,
  });

  final String displayName;
  final String headline;
  final String? photoUrl;

  String get resolvedName =>
      displayName.trim().isNotEmpty ? displayName.trim() : 'Your name';

  String get resolvedHeadline => headline.trim().isNotEmpty
      ? headline.trim()
      : 'Your headline · Tap edit to personalize';

  String get initials {
    final parts = resolvedName
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'Y';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}

/// Shared color helpers for Human Score pills & status tags respecting Light/Dark parity.
abstract final class StudioColors {
  static Color scoreTone(double score, LiquidTokens tokens) {
    final isDark = tokens.brightness == Brightness.dark;
    if (score >= 80) {
      return isDark ? const Color(0xFF34D399) : const Color(0xFF0F766E);
    }
    if (score >= 55) {
      return isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309);
    }
    return isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C);
  }

  static Color statusTone(DraftStatus status, LiquidTokens tokens) {
    final isDark = tokens.brightness == Brightness.dark;
    return switch (status) {
      DraftStatus.idea =>
        isDark ? const Color(0xFFA78BFA) : const Color(0xFF6D28D9),
      DraftStatus.draft => tokens.textSecondary,
      DraftStatus.ready =>
        isDark ? const Color(0xFF34D399) : const Color(0xFF0F766E),
      DraftStatus.published =>
        isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8),
    };
  }
}
