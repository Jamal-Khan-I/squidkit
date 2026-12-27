import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../editor/data/draft_media_service.dart';
import '../../editor/domain/linkedin_text_metrics.dart';
import '../domain/draft_models.dart';

/// Persistence layer wrapping Drift SQLite for drafts, snapshots, media paths,
/// and preview profile.
class DraftRepository {
  DraftRepository(this._db, {this._mediaService});

  final AppDatabase _db;
  final DraftMediaService? _mediaService;
  static const Uuid _uuid = Uuid();

  Stream<List<DraftModel>> watchDrafts() {
    return _db.watchDrafts().map(
      (rows) => rows.map(DraftModel.fromRow).toList(growable: false),
    );
  }

  Stream<DraftModel?> watchDraftById(String id) {
    return _db
        .watchDraftById(id)
        .map((row) => row == null ? null : DraftModel.fromRow(row));
  }

  Future<DraftModel?> getDraftById(String id) async {
    final row = await _db.getDraftById(id);
    return row == null ? null : DraftModel.fromRow(row);
  }

  Stream<List<DraftVersionModel>> watchVersions(String draftId) {
    return _db
        .watchDraftVersions(draftId)
        .map(
          (rows) => rows.map(DraftVersionModel.fromRow).toList(growable: false),
        );
  }

  Future<DraftModel> createDraft({
    String? id,
    String title = '',
    String body = '',
    DraftStatus status = DraftStatus.draft,
    List<String> tags = const <String>[],
    double? humanScore,
    DraftMediaType mediaType = DraftMediaType.none,
    List<String> mediaPaths = const <String>[],
    String? pdfTitle,
  }) async {
    final draftId = (id != null && id.isNotEmpty) ? id : _uuid.v4();
    final now = DateTime.now();
    final metrics = measureLinkedInText(body);

    await _db.insertDraft(
      DraftsCompanion.insert(
        id: draftId,
        title: Value(title),
        body: Value(body),
        status: Value(status.storageKey),
        tagsJson: Value(jsonEncode(tags)),
        humanScore: Value(humanScore),
        wordCount: Value(metrics.wordCount),
        charCount: Value(metrics.totalUnits),
        mediaType: Value(mediaType.storageKey),
        mediaPathsJson: Value(jsonEncode(mediaPaths)),
        pdfTitle: Value(pdfTitle),
        createdAt: Value(now),
        updatedAt: Value(now),
      ),
    );

    if (body.trim().isNotEmpty) {
      await saveVersionSnapshot(
        draftId: draftId,
        title: title,
        body: body,
        humanScore: humanScore,
        note: 'Initial version',
      );
    }

    return (await getDraftById(draftId))!;
  }

  Future<void> saveDraft({
    required String id,
    String? title,
    String? body,
    DraftStatus? status,
    double? humanScore,
    bool clearHumanScore = false,
    bool? isPinned,
    DraftMediaType? mediaType,
    List<String>? mediaPaths,
    String? pdfTitle,
    bool clearPdfTitle = false,
  }) async {
    final metrics = body != null ? measureLinkedInText(body) : null;
    await _db.updateDraftFields(
      id: id,
      title: title,
      body: body,
      status: status?.storageKey,
      humanScore: humanScore,
      clearHumanScore: clearHumanScore,
      wordCount: metrics?.wordCount,
      charCount: metrics?.totalUnits,
      isPinned: isPinned,
      mediaType: mediaType?.storageKey,
      mediaPathsJson: mediaPaths != null ? jsonEncode(mediaPaths) : null,
      pdfTitle: pdfTitle,
      clearPdfTitle: clearPdfTitle,
      updatedAt: DateTime.now(),
    );
  }

  Future<void> saveVersionSnapshot({
    required String draftId,
    required String title,
    required String body,
    required String note,
    double? humanScore,
  }) async {
    final existing = await _db.getDraftVersions(draftId);
    if (existing.isNotEmpty &&
        existing.first.body == body &&
        existing.first.title == title) {
      return;
    }

    final metrics = measureLinkedInText(body);
    await _db.insertDraftVersion(
      DraftVersionsCompanion.insert(
        id: _uuid.v4(),
        draftId: draftId,
        title: Value(title),
        body: Value(body),
        humanScore: Value(humanScore),
        wordCount: Value(metrics.wordCount),
        charCount: Value(metrics.totalUnits),
        note: Value(note),
        createdAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> restoreVersion({
    required DraftModel currentDraft,
    required DraftVersionModel version,
  }) async {
    if (currentDraft.body.trim().isNotEmpty ||
        currentDraft.title.trim().isNotEmpty) {
      await saveVersionSnapshot(
        draftId: currentDraft.id,
        title: currentDraft.title,
        body: currentDraft.body,
        humanScore: currentDraft.humanScore,
        note: 'Before restore',
      );
    }

    await saveDraft(
      id: currentDraft.id,
      title: version.title,
      body: version.body,
      humanScore: version.humanScore,
    );
  }

  Future<DraftModel> duplicateDraft(DraftModel source) async {
    final nextTitle = source.title.trim().isEmpty
        ? ''
        : '${source.title.trim()} (copy)';
    // Note: duplicated drafts start with text only to avoid aliasing shared media deletion.
    return createDraft(
      title: nextTitle,
      body: source.body,
      status: DraftStatus.draft,
      tags: source.tags,
      humanScore: source.humanScore,
    );
  }

  Future<void> deleteDraft(String id) async {
    final existing = await getDraftById(id);
    if (existing != null && existing.mediaPaths.isNotEmpty) {
      await _mediaService?.deleteMediaFiles(existing.mediaPaths);
    }
    await _db.deleteDraft(id);
  }

  Stream<AppPreference> watchPreferences() => _db.watchPreferences();

  Future<void> updatePreviewProfile({String? displayName, String? headline}) {
    return _db.updatePreviewProfile(
      displayName: displayName,
      headline: headline,
    );
  }
}

final draftRepositoryProvider = Provider<DraftRepository>((ref) {
  return DraftRepository(
    ref.watch(appDatabaseProvider),
    mediaService: ref.watch(draftMediaServiceProvider),
  );
});
