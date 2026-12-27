import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/liquid_tokens.dart';
import '../../../app/theme/theme_notifier.dart';
import '../../../core/auth/auth_notifier.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/auth/auth_state.dart';
import '../../../core/widgets/ambient_aura_background.dart';
import '../../../core/widgets/frosted_pill.dart';
import '../../../core/widgets/frosted_snackbar.dart';
import '../../../core/widgets/google_glyph_icon.dart';
import '../../../core/widgets/tonal_card.dart';
import '../../ai_engine/domain/ai_models.dart';
import '../../ai_engine/viewmodel/ai_engine_providers.dart';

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
                    SizedBox(width: tokens.spaceMd),
                    Expanded(
                      child: Text(
                        'Settings',
                        style: tokens.displayHeading(fontSize: 28),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: appearanceAsync.when(
                  loading: () => Center(
                    child: CircularProgressIndicator(color: tokens.accent),
                  ),
                  error: (err, _) => Padding(
                    padding: EdgeInsets.all(tokens.spaceMd),
                    child: TonalCard(
                      child: Text(
                        'Could not load saved preferences.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ),
                  data: (appearance) => ListView(
                    padding: EdgeInsets.all(tokens.spaceMd),
                    children: [
                      Text(
                        'Account',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      SizedBox(height: tokens.spaceSm),
                      _AccountStatusCard(
                        authState: authState,
                        onSignInTap: () => _handleGoogleSignIn(context, ref),
                        onSignOutTap: () =>
                            ref.read(authNotifierProvider.notifier).signOut(),
                      ),
                      SizedBox(height: tokens.spaceLg),
                      Text(
                        'AI Engine',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      SizedBox(height: tokens.spaceSm),
                      _AiEngineSettingsCard(
                        onTap: () => context.push('/settings/ai-keys'),
                      ),
                      SizedBox(height: tokens.spaceLg),
                      Text(
                        'Appearance',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      SizedBox(height: tokens.spaceSm),
                      TonalCard(
                        padding: EdgeInsets.all(tokens.spaceSm),
                        child: Row(
                          children: [
                            _ModeChip(
                              label: 'System',
                              icon: LucideIcons.monitor,
                              selected:
                                  appearance.themeMode == ThemeMode.system,
                              onTap: () => ref
                                  .read(themeNotifierProvider.notifier)
                                  .setThemeMode(ThemeMode.system),
                            ),
                            _ModeChip(
                              label: 'Light',
                              icon: LucideIcons.sun,
                              selected: appearance.themeMode == ThemeMode.light,
                              onTap: () => ref
                                  .read(themeNotifierProvider.notifier)
                                  .setThemeMode(ThemeMode.light),
                            ),
                            _ModeChip(
                              label: 'Dark',
                              icon: LucideIcons.moon,
                              selected: appearance.themeMode == ThemeMode.dark,
                              onTap: () => ref
                                  .read(themeNotifierProvider.notifier)
                                  .setThemeMode(ThemeMode.dark),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: tokens.spaceLg),
                      Text(
                        'Accent',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      SizedBox(height: tokens.spaceSm),
                      TonalCard(
                        padding: EdgeInsets.symmetric(
                          horizontal: tokens.spaceSm,
                          vertical: tokens.spaceXs,
                        ),
                        child: Column(
                          children: [
                            for (final accent in LiquidAccent.values)
                              _AccentTile(
                                accent: accent,
                                selected: appearance.accent == accent,
                                onTap: () => ref
                                    .read(themeNotifierProvider.notifier)
                                    .setAccent(accent),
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

class _AiEngineSettingsCard extends ConsumerWidget {
  const _AiEngineSettingsCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.liquid;
    final keysAsync = ref.watch(aiKeysStreamProvider);
    final clock = ref.watch(aiClockProvider);

    final subtitle = keysAsync.when(
      loading: () => 'Checking saved keys...',
      error: (_, _) => 'Manage your AI keys and backup order',
      data: (keys) {
        if (keys.isEmpty) {
          return 'No keys added yet · Tap to set up';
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
          return '$authErrors key${authErrors == 1 ? '' : 's'} need a quick check';
        }
        if (ready == 0 && cooling > 0) {
          return 'Paused briefly · Switching automatically';
        }
        final primary = keys.firstWhere(
          (k) => k.healthAt(now) == AiKeyHealth.ready,
          orElse: () => keys.first,
        );
        return '$ready ready · ${primary.provider.displayName} active';
      },
    );

    return TonalCard(
      padding: EdgeInsets.all(tokens.spaceMd),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: tokens.iconBadgeBg,
              borderRadius: BorderRadius.circular(tokens.radiusSmall + 2),
              border: tokens.iconBadgeBorder.a > 0
                  ? Border.all(color: tokens.iconBadgeBorder, width: 1)
                  : null,
            ),
            child: Icon(LucideIcons.keyRound, size: 20, color: tokens.accent),
          ),
          SizedBox(width: tokens.spaceMd - 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI Engine & Keys',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(LucideIcons.chevronRight, size: 18, color: tokens.textSecondary),
        ],
      ),
    );
  }
}

class _AccountStatusCard extends StatelessWidget {
  const _AccountStatusCard({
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
      padding: EdgeInsets.all(tokens.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _AccountAvatar(
                photoUrl: signedIn ? user.photoUrl : null,
                signedIn: signedIn,
              ),
              SizedBox(width: tokens.spaceMd - 2),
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
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      signedIn
                          ? (user.email ?? 'Google sync connected')
                          : 'Private on this device · Optional Google sync',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: tokens.spaceMd),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: Material(
              color: signedIn ? tokens.secondary : tokens.textPrimary,
              borderRadius: BorderRadius.circular(tokens.radiusPill),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: authState.isBusy
                    ? null
                    : (signedIn ? onSignOutTap : onSignInTap),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (authState.isBusy)
                        SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.8,
                            color: signedIn
                                ? tokens.textPrimary
                                : tokens.canvas,
                          ),
                        )
                      else if (signedIn)
                        Icon(
                          LucideIcons.logOut,
                          size: 16,
                          color: tokens.textPrimary,
                        )
                      else
                        GoogleGlyphIcon(size: 15, color: tokens.canvas),
                      const SizedBox(width: 8),
                      Text(
                        signedIn ? 'Sign out' : 'Continue with Google',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: signedIn ? tokens.textPrimary : tokens.canvas,
                        ),
                      ),
                    ],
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
          width: 44,
          height: 44,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallbackBadge(tokens),
        ),
      );
    }

    return _fallbackBadge(tokens);
  }

  Widget _fallbackBadge(LiquidTokens tokens) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: tokens.secondary,
        shape: BoxShape.circle,
      ),
      child: Icon(
        signedIn ? LucideIcons.user : LucideIcons.shieldCheck,
        size: 20,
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
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? tokens.secondary : Colors.transparent,
            borderRadius: BorderRadius.circular(tokens.radiusSmall + 2),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? tokens.accent : tokens.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: selected ? tokens.textPrimary : tokens.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccentTile extends StatelessWidget {
  const _AccentTile({
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  final LiquidAccent accent;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final swatch = accent.resolveFor(tokens.brightness);

    return InkWell(
      borderRadius: BorderRadius.circular(tokens.radiusSmall),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: tokens.spaceSm + 4,
          vertical: tokens.spaceSm + 6,
        ),
        child: Row(
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(color: swatch, shape: BoxShape.circle),
            ),
            SizedBox(width: tokens.spaceMd - 2),
            Expanded(
              child: Text(
                accent.label,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
            if (selected)
              Icon(LucideIcons.check, size: 18, color: tokens.accent),
          ],
        ),
      ),
    );
  }
}
