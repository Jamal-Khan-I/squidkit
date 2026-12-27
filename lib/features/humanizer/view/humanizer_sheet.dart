import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/liquid_tokens.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/frosted_sheet.dart';
import '../../../core/widgets/tonal_card.dart';
import '../../studio/domain/draft_models.dart';
import '../domain/humanizer_models.dart';
import '../viewmodel/humanizer_providers.dart';

/// Opens the Pre-Flight Humanizer Sheet displaying 5 check bars, detected
/// invisible chars / slop clichés / structural tells / unresolved placeholders,
/// opt-in punctuation toggles, and 1-tap Clean & Humanize with score delta.
Future<void> showHumanizerSheet(
  BuildContext context, {
  required String Function() getCurrentText,
  required Future<void> Function(HumanizeResult result) onApplyCleaned,
  required Future<void> Function(String previousText) onUndoLastClean,
}) {
  return showLiquidGlassSheet<void>(
    context,
    maxHeightFactor: 0.90,
    builder: (_) => _HumanizerSheetContent(
      getCurrentText: getCurrentText,
      onApplyCleaned: onApplyCleaned,
      onUndoLastClean: onUndoLastClean,
    ),
  );
}

class _HumanizerSheetContent extends ConsumerStatefulWidget {
  const _HumanizerSheetContent({
    required this.getCurrentText,
    required this.onApplyCleaned,
    required this.onUndoLastClean,
  });

  final String Function() getCurrentText;
  final Future<void> Function(HumanizeResult result) onApplyCleaned;
  final Future<void> Function(String previousText) onUndoLastClean;

  @override
  ConsumerState<_HumanizerSheetContent> createState() =>
      _HumanizerSheetContentState();
}

class _HumanizerSheetContentState
    extends ConsumerState<_HumanizerSheetContent> {
  final Set<String> _excludedTerms = <String>{};
  bool _replaceEmDashes = false;
  bool _replaceCurlyQuotes = false;
  HumanizeResult? _lastResult;
  String? _undoSnapshot;
  late String _liveText;

  @override
  void initState() {
    super.initState();
    _liveText = widget.getCurrentText();
  }

  HumanizeOptions get _options => HumanizeOptions(
    replaceEmDashes: _replaceEmDashes,
    replaceCurlyQuotes: _replaceCurlyQuotes,
    excludedTerms: _excludedTerms,
  );

  Future<void> _runClean() async {
    final service = await ref.read(offlineHumanizerServiceProvider.future);
    if (!mounted) return;
    final previous = _liveText;
    final result = service.humanize(previous, options: _options);
    if (!result.madeChanges) return;

    await widget.onApplyCleaned(result);
    if (!mounted) return;
    AppHaptics.medium();
    setState(() {
      _undoSnapshot = previous;
      _lastResult = result;
      _liveText = result.cleanedText;
    });
  }

  Future<void> _undo() async {
    final previous = _undoSnapshot;
    if (previous == null) return;
    await widget.onUndoLastClean(previous);
    if (!mounted) return;
    AppHaptics.light();
    setState(() {
      _liveText = previous;
      _undoSnapshot = null;
      _lastResult = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final detectorAsync = ref.watch(humanScoreDetectorProvider);

    return detectorAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => Padding(
        padding: EdgeInsets.all(tokens.spaceMd),
        child: Text(
          'Could not load offline slop lexicon.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
      data: (detector) {
        final report = detector.score(_liveText);
        final scoreTone = StudioColors.scoreTone(report.overallScore, tokens);

        final approvedSlopCount = report.slopHits
            .where((h) => !_excludedTerms.contains(h.normalizedKey))
            .fold<int>(0, (sum, h) => sum + h.count);
        final optInTypoCount =
            (_replaceEmDashes ? report.emDashCount : 0) +
            (_replaceCurlyQuotes ? report.curlyQuoteCount : 0);
        final pendingChanges =
            report.totalInvisibleCount + approvedSlopCount + optInTypoCount;

        final ctaParts = <String>[];
        if (report.totalInvisibleCount > 0) {
          ctaParts.add('${report.totalInvisibleCount} invisible');
        }
        if (approvedSlopCount > 0) {
          ctaParts.add(
            '$approvedSlopCount cliché${approvedSlopCount == 1 ? '' : 's'}',
          );
        }
        if (optInTypoCount > 0) {
          ctaParts.add('$optInTypoCount mark${optInTypoCount == 1 ? '' : 's'}');
        }

        final ctaLabel = pendingChanges == 0
            ? 'Already clean'
            : 'Clean & humanize (${ctaParts.join(', ')})';

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Fixed header
            Padding(
              padding: EdgeInsets.fromLTRB(
                tokens.spaceMd,
                tokens.spaceXs + 2,
                tokens.spaceMd,
                tokens.spaceSm + 2,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Human score',
                          style: tokens.displayHeading(fontSize: 22),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Offline 5-check local heuristic · Zero data leaves device',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: scoreTone.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(tokens.radiusPill),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${report.roundedScore}',
                          style: tokens.metricStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: scoreTone,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          report.verdict.label,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: scoreTone,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Scrollable solid tonal cards (zero BackdropFilter inside scroll!)
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  tokens.spaceMd,
                  0,
                  tokens.spaceMd,
                  tokens.spaceMd,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_lastResult != null) ...[
                      _DeltaBanner(result: _lastResult!, onUndo: _undo),
                      SizedBox(height: tokens.spaceSm + 4),
                    ],

                    if (report.unresolvedPlaceholders.isNotEmpty) ...[
                      _PlaceholderWarningCard(
                        placeholders: report.unresolvedPlaceholders,
                      ),
                      SizedBox(height: tokens.spaceSm + 4),
                    ],

                    // 5 Checks progress card
                    TonalCard(
                      level: TonalSurfaceLevel.secondary,
                      padding: EdgeInsets.all(tokens.spaceMd),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '5 local checks',
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(
                                        color: tokens.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ),
                              Text(
                                '60% avg + 40% lowest',
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      fontSize: 11,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          for (var i = 0; i < report.checks.length; i++) ...[
                            _CheckBarRow(
                              check: report.checks[i],
                              isWeakest:
                                  report.checks[i].id ==
                                      report.weakestCheck.id &&
                                  report.roundedScore < 80,
                            ),
                            if (i != report.checks.length - 1)
                              const SizedBox(height: 13),
                          ],
                        ],
                      ),
                    ),

                    // Invisible watermark chars
                    if (report.invisibleHits.isNotEmpty) ...[
                      SizedBox(height: tokens.spaceSm + 4),
                      _FindingsSectionCard(
                        icon: LucideIcons.eyeOff,
                        title:
                            'Invisible watermarks (${report.totalInvisibleCount})',
                        subtitle: 'Hidden copy-paste characters removed automatically.',
                        child: Column(
                          children: [
                            for (final hit in report.invisibleHits)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: tokens.elevated,
                                        borderRadius: BorderRadius.circular(
                                          tokens.radiusSmall - 4,
                                        ),
                                      ),
                                      child: Text(
                                        hit.codePointSpec,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              fontSize: 11,
                                              color: tokens.textPrimary,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        hit.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ),
                                    Text(
                                      '${hit.count}x',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: tokens.textPrimary,
                                            fontWeight: FontWeight.w600,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],

                    // Detected slop clichés (individually toggleable!)
                    if (report.slopHits.isNotEmpty) ...[
                      SizedBox(height: tokens.spaceSm + 4),
                      _FindingsSectionCard(
                        icon: LucideIcons.wandSparkles,
                        title: 'AI clichés (${report.totalSlopCount})',
                        subtitle: 'Tap any phrase to keep your original wording instead.',
                        child: Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final hit in report.slopHits)
                                _SlopToggleChip(
                                  hit: hit,
                                  approved: !_excludedTerms.contains(
                                    hit.normalizedKey,
                                  ),
                                  onTap: () {
                                    AppHaptics.selection();
                                    setState(() {
                                      if (_excludedTerms.contains(
                                        hit.normalizedKey,
                                      )) {
                                        _excludedTerms.remove(
                                          hit.normalizedKey,
                                        );
                                      } else {
                                        _excludedTerms.add(hit.normalizedKey);
                                      }
                                    });
                                  },
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    // Structural tells (flagged for human rewrite, never auto-rewritten)
                    if (report.structureFlags.isNotEmpty) ...[
                      SizedBox(height: tokens.spaceSm + 4),
                      _FindingsSectionCard(
                        icon: LucideIcons.triangleAlert,
                        title:
                            'Structural tells (${report.structureFlags.length})',
                        subtitle: 'Flagged for your rewrite. Clean & humanize never alters sentence shape.',
                        child: Column(
                          children: [
                            for (final flag in report.structureFlags)
                              Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(11),
                                  decoration: BoxDecoration(
                                    color: tokens.elevated,
                                    borderRadius: BorderRadius.circular(
                                      tokens.radiusSmall,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        flag.name,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelLarge
                                            ?.copyWith(fontSize: 13),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        flag.fix,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],

                    // Opt-in punctuation toggles (never forced!)
                    if (report.emDashCount > 0 ||
                        report.curlyQuoteCount > 0) ...[
                      SizedBox(height: tokens.spaceSm + 4),
                      TonalCard(
                        level: TonalSurfaceLevel.secondary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Text(
                                'Optional punctuation cleanup',
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(color: tokens.textPrimary),
                              ),
                            ),
                            if (report.emDashCount > 0)
                              _OptInToggleRow(
                                label:
                                    'Replace em-dashes with commas (${report.emDashCount})',
                                value: _replaceEmDashes,
                                onChanged: (v) =>
                                    setState(() => _replaceEmDashes = v),
                              ),
                            if (report.curlyQuoteCount > 0)
                              _OptInToggleRow(
                                label:
                                    'Straighten curly quotes (${report.curlyQuoteCount})',
                                value: _replaceCurlyQuotes,
                                onChanged: (v) =>
                                    setState(() => _replaceCurlyQuotes = v),
                              ),
                          ],
                        ),
                      ),
                    ],

                    if (report.invisibleHits.isEmpty &&
                        report.slopHits.isEmpty &&
                        report.structureFlags.isEmpty &&
                        report.unresolvedPlaceholders.isEmpty &&
                        _lastResult == null) ...[
                      SizedBox(height: tokens.spaceSm + 4),
                      TonalCard(
                        level: TonalSurfaceLevel.secondary,
                        padding: EdgeInsets.all(tokens.spaceMd),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.circleCheck,
                              size: 18,
                              color: StudioColors.scoreTone(85, tokens),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Zero invisible chars, clichés, or structural tells detected.',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: tokens.textPrimary),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // Fixed sticky CTA footer
            Padding(
              padding: EdgeInsets.fromLTRB(
                tokens.spaceMd,
                tokens.spaceXs,
                tokens.spaceMd,
                tokens.spaceMd,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: pendingChanges == 0 ? null : _runClean,
                      icon: const Icon(LucideIcons.sparkles, size: 17),
                      label: Text(
                        ctaLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DeltaBanner extends StatelessWidget {
  const _DeltaBanner({required this.result, required this.onUndo});

  final HumanizeResult result;
  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final positive = result.deltaRounded >= 0;
    final tone = positive
        ? StudioColors.scoreTone(85, tokens)
        : StudioColors.scoreTone(60, tokens);
    final sign = result.deltaRounded > 0 ? '+' : '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(tokens.radiusSmall + 4),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.trendingUp, size: 18, color: tone),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${result.beforeRounded} -> ${result.afterRounded} ($sign${result.deltaRounded})',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: tone,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  'Removed ${result.invisibleRemoved} invisible · Swapped ${result.slopReplaced} cliché${result.slopReplaced == 1 ? '' : 's'}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: tokens.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          TextButton(onPressed: onUndo, child: const Text('Undo')),
        ],
      ),
    );
  }
}

class _PlaceholderWarningCard extends StatelessWidget {
  const _PlaceholderWarningCard({required this.placeholders});

  final List<String> placeholders;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final tone = StudioColors.scoreTone(65, tokens);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(tokens.radiusSmall + 4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.braces, size: 16, color: tone),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Unresolved placeholders (${placeholders.length})',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: tone,
                    fontSize: 13,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final token in placeholders)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.elevated,
                    borderRadius: BorderRadius.circular(tokens.radiusPill),
                  ),
                  child: Text(
                    token,
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(color: tokens.textPrimary, fontSize: 11),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CheckBarRow extends StatelessWidget {
  const _CheckBarRow({required this.check, required this.isWeakest});

  final HumanCheckResult check;
  final bool isWeakest;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final tone = StudioColors.scoreTone(check.score, tokens);
    final fraction = (check.score / 100).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              check.id.label,
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(fontSize: 13, color: tokens.textPrimary),
            ),
            if (isWeakest) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(tokens.radiusPill),
                ),
                child: Text(
                  'Lowest',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: tone,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const Spacer(),
            Text(
              '${check.roundedScore}',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontSize: 13,
                color: tone,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(tokens.radiusPill),
          child: SizedBox(
            height: 6,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: tokens.textSecondary.withValues(alpha: 0.16)),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: fraction,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    color: tone,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          check.detail,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(fontSize: 11, color: tokens.textSecondary),
        ),
      ],
    );
  }
}

class _FindingsSectionCard extends StatelessWidget {
  const _FindingsSectionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;

    return TonalCard(
      level: TonalSurfaceLevel.secondary,
      padding: EdgeInsets.all(tokens.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: tokens.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
          child,
        ],
      ),
    );
  }
}

class _SlopToggleChip extends StatelessWidget {
  const _SlopToggleChip({
    required this.hit,
    required this.approved,
    required this.onTap,
  });

  final DetectedSlopHit hit;
  final bool approved;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final repl = hit.replace.isEmpty ? 'remove' : hit.replace;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: approved
              ? tokens.elevated
              : tokens.canvas.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(tokens.radiusPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              approved ? LucideIcons.check : LucideIcons.minus,
              size: 13,
              color: approved ? tokens.accent : tokens.textSecondary,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                '${hit.find} -> $repl',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  fontSize: 11,
                  color: approved ? tokens.textPrimary : tokens.textSecondary,
                  decoration: approved ? null : TextDecoration.lineThrough,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OptInToggleRow extends StatelessWidget {
  const _OptInToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: tokens.textPrimary),
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: tokens.onAccent,
            activeTrackColor: tokens.accent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
