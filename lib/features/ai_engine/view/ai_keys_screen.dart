import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/liquid_tokens.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/ambient_aura_background.dart';
import '../../../core/widgets/frosted_pill.dart';
import '../../../core/widgets/tonal_card.dart';
import '../domain/ai_models.dart';
import '../viewmodel/ai_engine_providers.dart';
import 'widgets/ai_key_editor_sheet.dart';
import 'widgets/ai_status_pills.dart';

class AiKeysScreen extends ConsumerStatefulWidget {
  const AiKeysScreen({super.key});

  @override
  ConsumerState<AiKeysScreen> createState() => _AiKeysScreenState();
}

class _AiKeysScreenState extends ConsumerState<AiKeysScreen> {
  Timer? _cooldownTimer;

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _syncCooldownTimer(List<AiProviderKey> keys, DateTime now) {
    final hasShortPause = keys.any(
      (key) =>
          key.healthAt(now) == AiKeyHealth.cooldown &&
          (key.cooldownReason == AiCooldownReason.rateLimit ||
              key.cooldownReason == AiCooldownReason.serverError ||
              key.cooldownReason == AiCooldownReason.none),
    );
    if (hasShortPause && _cooldownTimer == null) {
      _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) {
          _cooldownTimer?.cancel();
          _cooldownTimer = null;
          return;
        }
        setState(() {});
      });
    } else if (!hasShortPause && _cooldownTimer != null) {
      _cooldownTimer?.cancel();
      _cooldownTimer = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final keysAsync = ref.watch(aiKeysStreamProvider);
    final clock = ref.watch(aiClockProvider);
    final router = ref.watch(aiRouterServiceProvider);
    final now = clock();

    final loadedKeys = keysAsync.value;
    if (loadedKeys != null) {
      _syncCooldownTimer(loadedKeys, now);
    }

    return AmbientAuraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  tokens.spaceMd,
                  tokens.spaceSm,
                  tokens.spaceMd,
                  tokens.spaceSm,
                ),
                child: Row(
                  children: [
                    FrostedPill(
                      padding: const EdgeInsets.all(10),
                      onTap: () => context.pop(),
                      child: Icon(
                        LucideIcons.arrowLeft,
                        size: 18,
                        color: tokens.textPrimary,
                      ),
                    ),
                    SizedBox(width: tokens.spaceMd - 2),
                    Expanded(
                      child: Text(
                        'AI Engine & Keys',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tokens.displayHeading(fontSize: 24),
                      ),
                    ),
                    SizedBox(width: tokens.spaceSm),
                    FrostedPill(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      onTap: () => showAiKeyEditorSheet(context),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.plus,
                            size: 16,
                            color: tokens.accent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Add',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: tokens.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: keysAsync.when(
                  loading: () => Center(
                    child: CircularProgressIndicator(color: tokens.accent),
                  ),
                  error: (_, _) => Padding(
                    padding: EdgeInsets.all(tokens.spaceMd),
                    child: TonalCard(
                      child: Text(
                        'Could not load your saved keys right now.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ),
                  data: (keys) {
                    final status = router.buildPoolStatus(keys, now: now);

                    return ListView(
                      padding: EdgeInsets.fromLTRB(
                        tokens.spaceMd,
                        tokens.spaceSm,
                        tokens.spaceMd,
                        tokens.spaceXl,
                      ),
                      children: [
                        _CompactStatusBanner(status: status),
                        if (keys.isNotEmpty) ...[
                          SizedBox(height: tokens.spaceMd),
                          Padding(
                            padding: const EdgeInsets.only(left: 4, bottom: 8),
                            child: Text(
                              'KEY PRIORITY',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.9,
                                color: tokens.textSecondary,
                              ),
                            ),
                          ),
                          _GroupedKeyCard(
                            keys: keys,
                            now: now,
                            onReorder: (oldIndex, newIndex) {
                              AppHaptics.light();
                              ref
                                  .read(aiEngineControllerProvider.notifier)
                                  .reorder(keys, oldIndex, newIndex);
                            },
                            onTapKey: (key) =>
                                showAiKeyEditorSheet(context, existing: key),
                          ),
                        ],
                        SizedBox(height: tokens.spaceMd),
                        _PrivacyCaption(),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompactStatusBanner extends StatelessWidget {
  const _CompactStatusBanner({required this.status});

  final AiPoolStatus status;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;

    return TonalCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.refreshCw, size: 16, color: tokens.accent),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  status.headline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontSize: 15),
                ),
              ),
              const SizedBox(width: 8),
              AiHealthPill(
                health: status.badgeHealth,
                label: '${status.readyCount} ready',
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            status.isEmpty
                ? 'Tap + Add to start drafting. Pairing free Gemini + Groq '
                      'gives instant hooks and avoids wait times.'
                : 'Switches keys automatically if one hits a limit or slows down.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 12.5,
              height: 1.35,
              color: tokens.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupedKeyCard extends StatelessWidget {
  const _GroupedKeyCard({
    required this.keys,
    required this.now,
    required this.onReorder,
    required this.onTapKey,
  });

  final List<AiProviderKey> keys;
  final DateTime now;
  final void Function(int oldIndex, int newIndex) onReorder;
  final ValueChanged<AiProviderKey> onTapKey;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final dividerColor = tokens.brightness == Brightness.dark
        ? const Color(0x14FFFFFF)
        : const Color(0x12000000);

    return TonalCard(
      padding: EdgeInsets.zero,
      child: ReorderableListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        itemCount: keys.length,
        onReorderItem: onReorder,
        proxyDecorator: (child, index, animation) {
          return Material(
            color: tokens.elevated,
            elevation: 6,
            shadowColor: Colors.black.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: child,
          );
        },
        itemBuilder: (context, index) {
          final key = keys[index];
          final isLast = index == keys.length - 1;
          return Column(
            key: ValueKey(key.id),
            mainAxisSize: MainAxisSize.min,
            children: [
              _CompactKeyRow(
                index: index,
                apiKeyMeta: key,
                now: now,
                onTap: () => onTapKey(key),
              ),
              if (!isLast)
                Padding(
                  padding: const EdgeInsets.only(left: 62, right: 14),
                  child: Container(height: 1, color: dividerColor),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _CompactKeyRow extends StatelessWidget {
  const _CompactKeyRow({
    required this.index,
    required this.apiKeyMeta,
    required this.now,
    required this.onTap,
  });

  final int index;
  final AiProviderKey apiKeyMeta;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final health = apiKeyMeta.healthAt(now);
    final healthLabel = apiKeyMeta.healthLabelAt(now);

    return InkWell(
      onTap: () {
        AppHaptics.selection();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 11, 8, 11),
        child: Row(
          children: [
            AiProviderIconBox(
              provider: apiKeyMeta.provider,
              isLocal: apiKeyMeta.hasCustomEndpoint,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              flex: 2,
                              child: Text(
                                apiKeyMeta.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: apiKeyMeta.isEnabled
                                      ? tokens.textPrimary
                                      : tokens.textSecondary,
                                  height: 1.2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                apiKeyMeta.maskedDisplay,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: tokens.textSecondary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  height: 1.2,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      AiHealthPill(
                        health: health,
                        label: healthLabel,
                        reason: apiKeyMeta.cooldownReason,
                        compact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      AiTierPill(tier: apiKeyMeta.effectiveTier),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          apiKeyMeta.roleSummary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w400,
                            color: tokens.textSecondary,
                            height: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            ReorderableDragStartListener(
              index: index,
              child: Semantics(
                label: 'Reorder priority for ${apiKeyMeta.label}',
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 10,
                  ),
                  child: Icon(
                    LucideIcons.gripVertical,
                    size: 16,
                    color: tokens.textSecondary.withValues(alpha: 0.7),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrivacyCaption extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1.5),
            child: Icon(
              LucideIcons.lockKeyhole,
              size: 13,
              color: tokens.textSecondary,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Keys stay encrypted on this device only. Squidkit never shares '
              'your keys or connects to LinkedIn.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 12,
                height: 1.38,
                color: tokens.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
