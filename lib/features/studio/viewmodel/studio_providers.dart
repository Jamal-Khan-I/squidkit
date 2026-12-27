import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_notifier.dart';
import '../data/draft_repository.dart';
import '../domain/draft_models.dart';

final draftsStreamProvider = StreamProvider<List<DraftModel>>((ref) {
  return ref.watch(draftRepositoryProvider).watchDrafts();
});

final draftByIdStreamProvider = StreamProvider.family<DraftModel?, String>((
  ref,
  id,
) {
  return ref.watch(draftRepositoryProvider).watchDraftById(id);
});

final draftVersionsStreamProvider =
    StreamProvider.family<List<DraftVersionModel>, String>((ref, draftId) {
      return ref.watch(draftRepositoryProvider).watchVersions(draftId);
    });

final previewProfileProvider = StreamProvider<PreviewProfileModel>((ref) {
  final repo = ref.watch(draftRepositoryProvider);
  final authUser = ref.watch(authNotifierProvider.select((s) => s.user));
  return repo.watchPreferences().map((prefs) {
    final storedName = prefs.profileDisplayName.trim();
    final googleName = authUser?.displayName?.trim() ?? '';
    return PreviewProfileModel(
      displayName: storedName.isNotEmpty ? storedName : googleName,
      headline: prefs.profileHeadline,
      photoUrl: authUser?.photoUrl,
    );
  });
});

class StudioSearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String value) => state = value;

  void clear() => state = '';
}

final studioSearchQueryProvider =
    NotifierProvider<StudioSearchQueryNotifier, String>(
      StudioSearchQueryNotifier.new,
    );

class StudioFilterNotifier extends Notifier<DraftFilter> {
  @override
  DraftFilter build() => DraftFilter.all;

  void setFilter(DraftFilter filter) => state = filter;
}

final studioFilterProvider =
    NotifierProvider<StudioFilterNotifier, DraftFilter>(
      StudioFilterNotifier.new,
    );

final filteredDraftsProvider = Provider<AsyncValue<List<DraftModel>>>((ref) {
  final draftsAsync = ref.watch(draftsStreamProvider);
  final query = ref.watch(studioSearchQueryProvider).trim().toLowerCase();
  final filter = ref.watch(studioFilterProvider);

  return draftsAsync.whenData((drafts) {
    return drafts
        .where((draft) {
          final matchesFilter = switch (filter) {
            DraftFilter.all => true,
            DraftFilter.drafts =>
              draft.status == DraftStatus.draft ||
                  draft.status == DraftStatus.idea,
            DraftFilter.ready => draft.status == DraftStatus.ready,
            DraftFilter.pinned => draft.isPinned,
          };
          if (!matchesFilter) return false;
          if (query.isEmpty) return true;
          return draft.title.toLowerCase().contains(query) ||
              draft.body.toLowerCase().contains(query) ||
              (draft.pdfTitle?.toLowerCase().contains(query) ?? false);
        })
        .toList(growable: false);
  });
});

class StudioController extends Notifier<void> {
  @override
  void build() {}

  Future<void> togglePin(DraftModel draft) {
    return ref
        .read(draftRepositoryProvider)
        .saveDraft(id: draft.id, isPinned: !draft.isPinned);
  }

  Future<void> updateStatus(DraftModel draft, DraftStatus status) {
    return ref
        .read(draftRepositoryProvider)
        .saveDraft(id: draft.id, status: status);
  }

  Future<DraftModel> duplicate(DraftModel draft) {
    return ref.read(draftRepositoryProvider).duplicateDraft(draft);
  }

  Future<void> deleteDraft(String id) {
    return ref.read(draftRepositoryProvider).deleteDraft(id);
  }

  Future<void> updatePreviewProfile({
    required String displayName,
    required String headline,
  }) {
    return ref
        .read(draftRepositoryProvider)
        .updatePreviewProfile(
          displayName: displayName.trim(),
          headline: headline.trim(),
        );
  }
}

final studioControllerProvider = NotifierProvider<StudioController, void>(
  StudioController.new,
);
