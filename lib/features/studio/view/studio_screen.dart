import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/liquid_tokens.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/ambient_aura_background.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/frosted_pill.dart';
import '../../../core/widgets/frosted_sheet.dart';
import '../../../core/widgets/frosted_snackbar.dart';
import '../../../core/widgets/tonal_card.dart';
import '../../editor/data/draft_media_service.dart';
import '../domain/draft_models.dart';
import '../viewmodel/studio_providers.dart';

class StudioScreen extends ConsumerStatefulWidget {
  const StudioScreen({super.key});

  @override
  ConsumerState<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends ConsumerState<StudioScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _createAndOpenBlankDraft() {
    context.push('/studio/editor/new');
  }

  Future<void> _confirmDelete(DraftModel draft) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final tokens = dialogContext.liquid;
        return AlertDialog(
          backgroundColor: tokens.elevated,
          title: const Text('Delete draft?'),
          content: Text(
            'This removes "${draft.openingHook}" and its saved version history from this device.',
            style: Theme.of(dialogContext).textTheme.bodyMedium
                ?.copyWith(color: tokens.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;
    await ref.read(studioControllerProvider.notifier).deleteDraft(draft.id);
    if (!mounted) return;
    showFrostedSnackBar(
      context,
      message: 'Draft deleted.',
      icon: LucideIcons.trash2,
    );
  }

  void _showDraftActions(DraftModel draft) {
    showLiquidGlassSheet<void>(
      context,
      maxHeightFactor: 0.72,
      builder: (sheetContext) {
        final tokens = sheetContext.liquid;
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            tokens.spaceMd,
            tokens.spaceSm,
            tokens.spaceMd,
            tokens.spaceMd,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                draft.openingHook,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tokens.displayHeading(fontSize: 20),
              ),
              SizedBox(height: tokens.spaceMd),
              _SheetActionRow(
                icon: draft.isPinned ? LucideIcons.pinOff : LucideIcons.pin,
                label: draft.isPinned ? 'Unpin draft' : 'Pin to top',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  ref.read(studioControllerProvider.notifier).togglePin(draft);
                },
              ),
              SizedBox(height: tokens.spaceSm),
              Text(
                'Move status',
                style: Theme.of(sheetContext).textTheme.labelMedium,
              ),
              SizedBox(height: tokens.spaceXs + 2),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final status in DraftStatus.values)
                    _InlineStatusPill(
                      status: status,
                      selected: draft.status == status,
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        ref
                            .read(studioControllerProvider.notifier)
                            .updateStatus(draft, status);
                      },
                    ),
                ],
              ),
              SizedBox(height: tokens.spaceMd),
              _SheetActionRow(
                icon: LucideIcons.copy,
                label: 'Duplicate draft',
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  final copy = await ref
                      .read(studioControllerProvider.notifier)
                      .duplicate(draft);
                  if (!mounted) return;
                  context.push('/studio/editor/${copy.id}');
                },
              ),
              SizedBox(height: tokens.spaceSm),
              _SheetActionRow(
                icon: LucideIcons.trash2,
                label: 'Delete draft',
                destructive: true,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _confirmDelete(draft);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final allDraftsAsync = ref.watch(draftsStreamProvider);
    final filteredAsync = ref.watch(filteredDraftsProvider);
    final activeFilter = ref.watch(studioFilterProvider);
    final searchQuery = ref.watch(studioSearchQueryProvider);

    final allDrafts = allDraftsAsync.value ?? const <DraftModel>[];
    final countAll = allDrafts.length;
    final countDrafts = allDrafts
        .where(
          (d) => d.status == DraftStatus.draft || d.status == DraftStatus.idea,
        )
        .length;
    final countReady = allDrafts
        .where((d) => d.status == DraftStatus.ready)
        .length;
    final countPinned = allDrafts.where((d) => d.isPinned).length;

    int countFor(DraftFilter filter) => switch (filter) {
      DraftFilter.all => countAll,
      DraftFilter.drafts => countDrafts,
      DraftFilter.ready => countReady,
      DraftFilter.pinned => countPinned,
    };

    final dividerColor = tokens.brightness == Brightness.dark
        ? const Color(0x14FFFFFF)
        : const Color(0x12000000);

    return AmbientAuraBackground(
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Compact top header (no extra greeting line)
            Padding(
              padding: EdgeInsets.fromLTRB(
                tokens.spaceMd,
                10,
                tokens.spaceMd,
                10,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Studio',
                      style: tokens.displayHeading(fontSize: 28),
                    ),
                  ),
                  FrostedPill(
                    padding: const EdgeInsets.all(9),
                    onTap: () => context.push('/settings'),
                    child: Icon(
                      LucideIcons.settings,
                      size: 18,
                      color: tokens.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: filteredAsync.when(
                loading: () => Center(
                  child: CircularProgressIndicator(color: tokens.accent),
                ),
                error: (_, _) => Padding(
                  padding: EdgeInsets.all(tokens.spaceMd),
                  child: TonalCard(
                    child: Text(
                      'Could not load drafts from local storage.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ),
                data: (filtered) {
                  if (allDrafts.isEmpty) {
                    return ListView(
                      padding: EdgeInsets.fromLTRB(
                        tokens.spaceMd,
                        6,
                        tokens.spaceMd,
                        108,
                      ),
                      children: [
                        EmptyStateView(
                          icon: LucideIcons.penTool,
                          title: 'Your writing studio is empty',
                          message: 'Drafts stay private on this device with live LinkedIn previews and an offline Human Score check.',
                          actionLabel: 'Write first post',
                          actionIcon: LucideIcons.plus,
                          onAction: _createAndOpenBlankDraft,
                        ),
                      ],
                    );
                  }

                  final now = DateTime.now();
                  return ListView(
                    padding: EdgeInsets.fromLTRB(
                      tokens.spaceMd,
                      0,
                      tokens.spaceMd,
                      108,
                    ),
                    children: [
                      _StudioControlsHeader(
                        searchController: _searchController,
                        searchQuery: searchQuery,
                        activeFilter: activeFilter,
                        countFor: countFor,
                        onSearchChanged: (value) => ref
                            .read(studioSearchQueryProvider.notifier)
                            .setQuery(value),
                        onClearSearch: () {
                          _searchController.clear();
                          ref.read(studioSearchQueryProvider.notifier).clear();
                        },
                        onFilterSelected: (filter) {
                          AppHaptics.selection();
                          ref
                              .read(studioFilterProvider.notifier)
                              .setFilter(filter);
                        },
                      ),
                      if (filtered.isEmpty)
                        EmptyStateView(
                          icon: LucideIcons.searchX,
                          title: 'No matching drafts',
                          message: 'Try a different filter or clear your search query.',
                          actionLabel: 'Clear filters',
                          actionIcon: LucideIcons.rotateCcw,
                          onAction: () {
                            _searchController.clear();
                            ref
                                .read(studioSearchQueryProvider.notifier)
                                .clear();
                            ref
                                .read(studioFilterProvider.notifier)
                                .setFilter(DraftFilter.all);
                          },
                        )
                      else
                        // ONE unified rounded card matching /settings/ai-keys
                        TonalCard(
                          padding: EdgeInsets.zero,
                          borderRadius: tokens.radiusMedium,
                          child: Column(
                            children: [
                              for (var i = 0; i < filtered.length; i++) ...[
                                _CompactDraftRow(
                                  draft: filtered[i],
                                  now: now,
                                  onTap: () => context.push(
                                    '/studio/editor/${filtered[i].id}',
                                  ),
                                  onMoreTap: () =>
                                      _showDraftActions(filtered[i]),
                                ),
                                if (i != filtered.length - 1)
                                  Container(
                                    height: 1,
                                    margin: const EdgeInsets.only(left: 14),
                                    color: dividerColor,
                                  ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StudioControlsHeader extends StatelessWidget {
  const _StudioControlsHeader({
    required this.searchController,
    required this.searchQuery,
    required this.activeFilter,
    required this.countFor,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onFilterSelected,
  });

  final TextEditingController searchController;
  final String searchQuery;
  final DraftFilter activeFilter;
  final int Function(DraftFilter) countFor;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final ValueChanged<DraftFilter> onFilterSelected;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Slim ~40px search bar
          TonalCard(
            level: TonalSurfaceLevel.elevated,
            borderRadius: tokens.radiusPill,
            padding: const EdgeInsets.symmetric(horizontal: 13),
            child: SizedBox(
              height: 40,
              child: Row(
                children: [
                  Icon(
                    LucideIcons.search,
                    size: 15,
                    color: tokens.textSecondary,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: TextField(
                      controller: searchController,
                      onChanged: onSearchChanged,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(fontSize: 13.5),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                        hintText: 'Search drafts...',
                        hintStyle: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(
                              fontSize: 13.5,
                              color: tokens.textSecondary,
                            ),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  if (searchQuery.isNotEmpty)
                    GestureDetector(
                      onTap: onClearSearch,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          LucideIcons.x,
                          size: 15,
                          color: tokens.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          // Slim ~30px filter pills
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final filter in DraftFilter.values) ...[
                  _FilterChipPill(
                    label: filter.label,
                    count: countFor(filter),
                    selected: activeFilter == filter,
                    onTap: () => onFilterSelected(filter),
                  ),
                  if (filter != DraftFilter.values.last)
                    const SizedBox(width: 7),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: selected ? tokens.textPrimary : tokens.elevated,
          borderRadius: BorderRadius.circular(tokens.radiusPill),
          border: !selected && tokens.cardBorder.a > 0
              ? Border.all(color: tokens.cardBorder, width: 1)
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? tokens.canvas : tokens.textPrimary,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              '$count',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 11,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: selected
                    ? tokens.canvas.withValues(alpha: 0.72)
                    : tokens.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dense Apple Notes / Linear-style draft row inside the unified Studio card.
/// Strictly zero BackdropFilter inside scrollables.
class _CompactDraftRow extends ConsumerWidget {
  const _CompactDraftRow({
    required this.draft,
    required this.now,
    required this.onTap,
    required this.onMoreTap,
  });

  final DraftModel draft;
  final DateTime now;
  final VoidCallback onTap;
  final VoidCallback onMoreTap;

  Color _dotColor(DraftStatus status, LiquidTokens tokens) {
    final isDark = tokens.brightness == Brightness.dark;
    return switch (status) {
      DraftStatus.ready =>
        isDark ? const Color(0xFF34D399) : const Color(0xFF0F766E),
      DraftStatus.draft =>
        isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
      DraftStatus.idea =>
        isDark ? const Color(0xFFA78BFA) : const Color(0xFF6D28D9),
      DraftStatus.published =>
        isDark ? const Color(0xFF60A5FA) : const Color(0xFF1D4ED8),
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.liquid;
    final dotColor = _dotColor(draft.status, tokens);
    final preview = draft.bodyPreview;
    final score = draft.humanScore;

    // Build concise inline metadata line (`142w · Human 94 · PDF · 8p`)
    final metaParts = <String>[];
    if (draft.wordCount > 0) {
      metaParts.add('${draft.wordCount}w');
    }
    if (score != null && draft.wordCount >= 20) {
      metaParts.add('Human ${score.round().clamp(0, 100)}');
    }
    if (draft.mediaType == DraftMediaType.images &&
        draft.mediaPaths.isNotEmpty) {
      final n = draft.mediaPaths.length;
      metaParts.add(n == 1 ? '1 photo' : '$n photos');
    } else if (draft.mediaType == DraftMediaType.pdf &&
        draft.mediaPaths.isNotEmpty) {
      final pdfPath = draft.mediaPaths.first;
      final cached = ref
          .read(draftMediaServiceProvider)
          .getCachedPdfSummary(pdfPath);
      final pages =
          cached?.pageCount ??
          ref.watch(pdfSummaryProvider(pdfPath)).value?.pageCount ??
          0;
      metaParts.add(pages > 0 ? 'PDF · ${pages}p' : 'PDF');
    }
    final metaLine = metaParts.join(' · ');

    return InkWell(
      onTap: () {
        AppHaptics.selection();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top line: bold title + status dot / pin + short time + "..." button
            Row(
              children: [
                Expanded(
                  child: Text(
                    draft.openingHook,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (draft.isPinned) ...[
                  Icon(LucideIcons.pin, size: 11, color: tokens.accent),
                  const SizedBox(width: 5),
                ],
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  draft.shortRelativeUpdatedLabel(now),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 11,
                    color: tokens.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 2),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onMoreTap,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 2, 0, 2),
                    child: Icon(
                      LucideIcons.ellipsis,
                      size: 15,
                      color: tokens.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            // Lower lines: 1-line snippet + inline metadata (+ optional 44x44 thumbnail)
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (preview.isNotEmpty)
                        Text(
                          preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                fontSize: 12.5,
                                color: tokens.textSecondary,
                                height: 1.32,
                              ),
                        ),
                      if (metaLine.isNotEmpty) ...[
                        if (preview.isNotEmpty) const SizedBox(height: 3),
                        Text(
                          metaLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                fontSize: 11,
                                color: tokens.textSecondary.withValues(
                                  alpha: 0.85,
                                ),
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (draft.hasMedia) ...[
                  const SizedBox(width: 10),
                  _RowMediaThumbnail(draft: draft),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RowMediaThumbnail extends ConsumerWidget {
  const _RowMediaThumbnail({required this.draft});

  final DraftModel draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.liquid;

    if (draft.mediaType == DraftMediaType.images &&
        draft.mediaPaths.isNotEmpty) {
      final file = File(draft.mediaPaths.first);
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: file.existsSync()
            ? Image.file(
                file,
                width: 44,
                height: 44,
                fit: BoxFit.cover,
                cacheWidth: 132,
                errorBuilder: (_, _, _) => _fallbackTile(
                  tokens,
                  LucideIcons.image,
                  tokens.textSecondary,
                ),
              )
            : _fallbackTile(tokens, LucideIcons.image, tokens.textSecondary),
      );
    }

    if (draft.mediaType == DraftMediaType.pdf && draft.mediaPaths.isNotEmpty) {
      final pdfPath = draft.mediaPaths.first;
      final cached = ref
          .read(draftMediaServiceProvider)
          .getCachedPdfSummary(pdfPath);
      final cover =
          cached?.coverPng ??
          ref.watch(pdfSummaryProvider(pdfPath)).value?.coverPng;

      if (cover != null) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.memory(
            cover,
            width: 44,
            height: 44,
            fit: BoxFit.cover,
            gaplessPlayback: true,
          ),
        );
      }

      return _fallbackTile(tokens, LucideIcons.fileText, tokens.accent);
    }

    return const SizedBox.shrink();
  }

  Widget _fallbackTile(LiquidTokens tokens, IconData icon, Color iconColor) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: tokens.secondary,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 18, color: iconColor),
    );
  }
}

class _SheetActionRow extends StatelessWidget {
  const _SheetActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final fg = destructive ? const Color(0xFFE5484D) : tokens.textPrimary;

    return TonalCard(
      level: TonalSurfaceLevel.secondary,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, size: 17, color: fg),
          const SizedBox(width: 12),
          Text(
            label,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}

class _InlineStatusPill extends StatelessWidget {
  const _InlineStatusPill({
    required this.status,
    required this.selected,
    required this.onTap,
  });

  final DraftStatus status;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final tone = StudioColors.statusTone(status, tokens);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? tone.withValues(alpha: 0.18) : tokens.secondary,
          borderRadius: BorderRadius.circular(tokens.radiusPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              status.icon,
              size: 13,
              color: selected ? tone : tokens.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              status.label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: selected ? tone : tokens.textPrimary,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
