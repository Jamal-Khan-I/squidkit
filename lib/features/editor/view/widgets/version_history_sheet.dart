import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/liquid_tokens.dart';
import '../../../../core/widgets/frosted_sheet.dart';
import '../../../../core/widgets/tonal_card.dart';
import '../../../studio/domain/draft_models.dart';
import '../../../studio/viewmodel/studio_providers.dart';

/// Opens the lightweight draft version history sheet backed by `draft_versions`.
Future<void> showVersionHistorySheet(
  BuildContext context, {
  required String draftId,
  required Future<void> Function(DraftVersionModel version) onRestore,
}) {
  return showLiquidGlassSheet<void>(
    context,
    maxHeightFactor: 0.80,
    builder: (_) =>
        _VersionHistorySheetContent(draftId: draftId, onRestore: onRestore),
  );
}

class _VersionHistorySheetContent extends ConsumerWidget {
  const _VersionHistorySheetContent({
    required this.draftId,
    required this.onRestore,
  });

  final String draftId;
  final Future<void> Function(DraftVersionModel version) onRestore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.liquid;
    final versionsAsync = ref.watch(draftVersionsStreamProvider(draftId));
    final formatter = DateFormat('MMM d · HH:mm');

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            tokens.spaceMd,
            tokens.spaceXs + 2,
            tokens.spaceMd,
            tokens.spaceSm,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Version history',
                      style: tokens.displayHeading(fontSize: 22),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Automatic snapshots stay local on this device.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Flexible(
          child: versionsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => Padding(
              padding: EdgeInsets.all(tokens.spaceMd),
              child: Text(
                'Could not load snapshot history.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            data: (versions) {
              if (versions.isEmpty) {
                return Padding(
                  padding: EdgeInsets.all(tokens.spaceLg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        LucideIcons.history,
                        size: 28,
                        color: tokens.textSecondary,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'No snapshots yet',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Snapshots are captured automatically as you edit, humanize, or restore.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                );
              }

              return ListView.separated(
                shrinkWrap: true,
                padding: EdgeInsets.fromLTRB(
                  tokens.spaceMd,
                  tokens.spaceXs,
                  tokens.spaceMd,
                  tokens.spaceMd,
                ),
                itemCount: versions.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final version = versions[index];
                  final score = version.humanScore;

                  return TonalCard(
                    level: TonalSurfaceLevel.secondary,
                    padding: EdgeInsets.all(tokens.spaceMd),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                version.note,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(color: tokens.textPrimary),
                              ),
                            ),
                            Text(
                              formatter.format(version.createdAt),
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          version.excerpt,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Text(
                              '${version.wordCount} w · ${version.charCount} c',
                              style: Theme.of(context).textTheme.labelSmall
                                  ?.copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                            ),
                            if (score != null) ...[
                              const SizedBox(width: 8),
                              Text(
                                'Score ${score.round()}',
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      color: StudioColors.scoreTone(
                                        score,
                                        tokens,
                                      ),
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ],
                            const Spacer(),
                            TextButton.icon(
                              onPressed: () async {
                                Navigator.of(context).pop();
                                await onRestore(version);
                              },
                              icon: const Icon(LucideIcons.rotateCcw, size: 14),
                              label: const Text('Restore'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
