import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/liquid_tokens.dart';
import '../../../app/theme/theme_notifier.dart';
import '../../../core/auth/auth_notifier.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/auth/auth_state.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/ambient_aura_background.dart';
import '../../../core/widgets/frosted_pill.dart';
import '../../../core/widgets/frosted_snackbar.dart';
import '../../../core/widgets/tonal_card.dart';
import '../../ai_engine/domain/ai_models.dart';
import '../../ai_engine/viewmodel/ai_engine_providers.dart';
import '../../studio/domain/draft_models.dart';
import '../../studio/view/widgets/quick_create_sheets.dart';
import '../../studio/viewmodel/studio_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _handleGoogleSignIn(BuildContext context, WidgetRef ref) async {
    final result = await ref
        .read(authNotifierProvider.notifier)
        .signInWithGoogle();
    if (!context.mounted) return;

    switch (result) {
      case AuthSignedIn():
        showFrostedSnackBar(
          context,
          message: 'Signed in with Google sync.',
          icon: LucideIcons.circleCheck,
        );
      case AuthFirebaseUnconfigured():
        showFrostedSnackBar(
          context,
          message: kFirebaseUnconfiguredMessage,
          icon: LucideIcons.cloudOff,
        );
      case AuthCancelled():
        break;
      case AuthFailed(:final message):
        showFrostedSnackBar(
          context,
          message: message,
          icon: LucideIcons.circleAlert,
        );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.liquid;
    final appearanceAsync = ref.watch(themeNotifierProvider);
    final authState = ref.watch(authNotifierProvider);
    final dividerColor = tokens.brightness == Brightness.dark
        ? const Color(0x14FFFFFF)
        : const Color(0x12000000);

    return AmbientAuraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  tokens.spaceMd,
                  10,
                  tokens.spaceMd,
                  10,
                ),
                child: Row(
                  children: [
                    FrostedPill(
                      padding: const EdgeInsets.all(9),
                      onTap: () => context.pop(),
                      child: Icon(
                        LucideIcons.arrowLeft,
                        size: 18,
                        color: tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Settings',
                        style: tokens.displayHeading(fontSize: 26),
                      ),
                    ),
                  ],
                ),
              ),
              Container(height: 1, color: dividerColor),
              Expanded(
                child: appearanceAsync.when(
                  loading: () => Center(
                    child: CircularProgressIndicator(color: tokens.accent),
                  ),
                  error: (_, _) => Padding(
                    padding: EdgeInsets.all(tokens.spaceMd),
                    child: TonalCard(
                      child: Text(
                        'Could not load saved preferences.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ),
                  data: (appearance) => ListView(
                    padding: EdgeInsets.fromLTRB(
                      tokens.spaceMd,
                      14,
                      tokens.spaceMd,
                      24,
                    ),
                    children: [
                      // Compact single-row Account card
                      _AccountStatusRowCard(
                        authState: authState,
                        onSignInTap: () => _handleGoogleSignIn(context, ref),
                        onSignOutTap: () =>
                            ref.read(authNotifierProvider.notifier).signOut(),
                      ),
                      const SizedBox(height: 18),

                      // WORKSPACE group (single unified card)
                      const _SectionLabel('WORKSPACE'),
                      const SizedBox(height: 6),
                      TonalCard(
                        padding: EdgeInsets.zero,
                        borderRadius: tokens.radiusMedium,
                        child: Column(
                          children: [
                            const _PreviewProfileRow(),
                            Container(
                              height: 1,
                              margin: const EdgeInsets.only(left: 56),
                              color: dividerColor,
                            ),
                            _AiEngineRow(
                              onTap: () => context.push('/settings/ai-keys'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),

                      // APPEARANCE group (single unified card with horizontal accent pills)
                      const _SectionLabel('APPEARANCE'),
                      const SizedBox(height: 6),
                      TonalCard(
                        padding: EdgeInsets.zero,
                        borderRadius: tokens.radiusMedium,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Row(
                                children: [
                                  _ModeChip(
                                    label: 'System',
                                    icon: LucideIcons.monitor,
                                    selected:
                                        appearance.themeMode ==
                                        ThemeMode.system,
                                    onTap: () => ref
                                        .read(themeNotifierProvider.notifier)
                                        .setThemeMode(ThemeMode.system),
                                  ),
                                  _ModeChip(
                                    label: 'Light',
                                    icon: LucideIcons.sun,
                                    selected:
                                        appearance.themeMode == ThemeMode.light,
                                    onTap: () => ref
                                        .read(themeNotifierProvider.notifier)
                                        .setThemeMode(ThemeMode.light),
                                  ),
                                  _ModeChip(
                                    label: 'Dark',
                                    icon: LucideIcons.moon,
                                    selected:
                                        appearance.themeMode == ThemeMode.dark,
                                    onTap: () => ref
                                        .read(themeNotifierProvider.notifier)
                                        .setThemeMode(ThemeMode.dark),
                                  ),
                                ],
                              ),
                            ),
                            Container(height: 1, color: dividerColor),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                12,
                                10,
                                12,
                                12,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Accent',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w500,
                                          color: tokens.textSecondary,
                                        ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      _AccentPill(
                                        accent: LiquidAccent.vermilion,
                                        shortLabel: 'Vermilion',
                                        selected:
                                            appearance.accent ==
                                            LiquidAccent.vermilion,
                                        onTap: () => ref
                                            .read(
                                              themeNotifierProvider.notifier,
                                            )
                                            .setAccent(LiquidAccent.vermilion),
                                      ),
                                      const SizedBox(width: 7),
                                      _AccentPill(
                                        accent: LiquidAccent.cobalt,
                                        shortLabel: 'Cobalt',
                                        selected:
                                            appearance.accent ==
                                            LiquidAccent.cobalt,
                                        onTap: () => ref
                                            .read(
                                              themeNotifierProvider.notifier,
                                            )
                                            .setAccent(LiquidAccent.cobalt),
                                      ),
                                      const SizedBox(width: 7),
                                      _AccentPill(
                                        accent: LiquidAccent.monochrome,
                                        shortLabel: 'Monochrome',
                                        selected:
                                            appearance.accent ==
                                            LiquidAccent.monochrome,
                                        onTap: () => ref
                                            .read(
                                              themeNotifierProvider.notifier,
                                            )
                                            .setAccent(LiquidAccent.monochrome),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.7,
          color: tokens.textSecondary,
        ),
      ),
    );
  }
}

class _AccountStatusRowCard extends StatelessWidget {
  const _AccountStatusRowCard({
    required this.authState,
    required this.onSignInTap,
    required this.onSignOutTap,
  });

  final AuthState authState;
  final VoidCallback onSignInTap;
  final VoidCallback onSignOutTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final user = authState.user;
    final signedIn = authState.isSignedIn && user != null;

    return TonalCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          _AccountAvatar(
            photoUrl: signedIn ? user.photoUrl : null,
            signedIn: signedIn,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  signedIn
                      ? (user.displayName?.trim().isNotEmpty == true
                            ? user.displayName!
                            : 'Google account')
                      : 'Local workspace',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  signedIn
                      ? (user.email ?? 'Google sync connected')
                      : 'Stored on this device',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Material(
            color: signedIn ? tokens.secondary : tokens.textPrimary,
            borderRadius: BorderRadius.circular(tokens.radiusPill),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: authState.isBusy
                  ? null
                  : (signedIn ? onSignOutTap : onSignInTap),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: authState.isBusy
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          color: signedIn ? tokens.textPrimary : tokens.canvas,
                        ),
                      )
                    : Text(
                        signedIn ? 'Sign out' : 'Sign in',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: signedIn
                                  ? tokens.textPrimary
                                  : tokens.canvas,
                            ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewProfileRow extends ConsumerWidget {
  const _PreviewProfileRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.liquid;
    final profile =
        ref.watch(previewProfileProvider).value ?? const PreviewProfileModel();

    return InkWell(
      onTap: () {
        AppHaptics.selection();
        showPreviewProfileEditorSheet(
          context,
          initialName: profile.displayName,
          initialHeadline: profile.headline,
        );
      },
      child: SizedBox(
        height: 54,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: tokens.iconBadgeBg,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Center(
                  child: Text(
                    profile.initials,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 11.5,
                      color: tokens.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Preview profile',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontSize: 14,
                        color: tokens.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      profile.resolvedName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: tokens.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AiEngineRow extends ConsumerWidget {
  const _AiEngineRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.liquid;
    final keysAsync = ref.watch(aiKeysStreamProvider);
    final clock = ref.watch(aiClockProvider);

    final subtitle = keysAsync.when(
      loading: () => 'Checking saved keys...',
      error: (_, _) => 'Manage keys & backup order',
      data: (keys) {
        if (keys.isEmpty) {
          return 'No keys added yet';
        }
        final now = clock();
        final ready = keys
            .where((k) => k.healthAt(now) == AiKeyHealth.ready)
            .length;
        final authErrors = keys
            .where((k) => k.healthAt(now) == AiKeyHealth.authError)
            .length;
        final cooling = keys
            .where((k) => k.healthAt(now) == AiKeyHealth.cooldown)
            .length;

        if (authErrors > 0 && ready == 0) {
          return '$authErrors key${authErrors == 1 ? '' : 's'} need a check';
        }
        if (ready == 0 && cooling > 0) {
          return 'Paused briefly · Switching';
        }
        final primary = keys.firstWhere(
          (k) => k.healthAt(now) == AiKeyHealth.ready,
          orElse: () => keys.first,
        );
        return '$ready ready · ${primary.provider.displayName}';
      },
    );

    return InkWell(
      onTap: () {
        AppHaptics.selection();
        onTap();
      },
      child: SizedBox(
        height: 54,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: tokens.iconBadgeBg,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  LucideIcons.keyRound,
                  size: 16,
                  color: tokens.accent,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI Engine & Keys',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontSize: 14,
                        color: tokens.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: tokens.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountAvatar extends StatelessWidget {
  const _AccountAvatar({required this.photoUrl, required this.signedIn});

  final String? photoUrl;
  final bool signedIn;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;

    if (photoUrl != null && photoUrl!.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          photoUrl!,
          width: 36,
          height: 36,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallbackBadge(tokens),
        ),
      );
    }

    return _fallbackBadge(tokens);
  }

  Widget _fallbackBadge(LiquidTokens tokens) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: tokens.secondary,
        shape: BoxShape.circle,
      ),
      child: Icon(
        signedIn ? LucideIcons.user : LucideIcons.shieldCheck,
        size: 17,
        color: signedIn ? tokens.accent : tokens.textPrimary,
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          AppHaptics.selection();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? tokens.secondary : Colors.transparent,
            borderRadius: BorderRadius.circular(tokens.radiusSmall + 2),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: selected ? tokens.accent : tokens.textSecondary,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? tokens.textPrimary : tokens.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccentPill extends StatelessWidget {
  const _AccentPill({
    required this.accent,
    required this.shortLabel,
    required this.selected,
    required this.onTap,
  });

  final LiquidAccent accent;
  final String shortLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final swatch = accent.resolveFor(tokens.brightness);

    return Expanded(
      child: GestureDetector(
        onTap: () {
          AppHaptics.selection();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? tokens.secondary : Colors.transparent,
            borderRadius: BorderRadius.circular(tokens.radiusPill),
            border: Border.all(
              color: selected
                  ? swatch.withValues(alpha: 0.55)
                  : (tokens.brightness == Brightness.dark
                        ? const Color(0x18FFFFFF)
                        : const Color(0x14000000)),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: swatch,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  shortLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? tokens.textPrimary : tokens.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
