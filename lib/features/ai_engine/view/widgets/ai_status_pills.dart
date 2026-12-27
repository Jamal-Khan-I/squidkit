import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/liquid_tokens.dart';
import '../../domain/ai_models.dart';

/// Semantic tonal colors for compact AI status pills in Light and Dark modes.
class AiHealthPalette {
  const AiHealthPalette({required this.foreground, required this.background});

  final Color foreground;
  final Color background;

  static AiHealthPalette forHealth(
    AiKeyHealth health,
    LiquidTokens tokens, {
    AiCooldownReason reason = AiCooldownReason.none,
  }) {
    final isDark = tokens.brightness == Brightness.dark;
    if (health == AiKeyHealth.cooldown &&
        (reason == AiCooldownReason.dailyQuota ||
            reason == AiCooldownReason.noCredits)) {
      return AiHealthPalette(
        foreground: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
        background: isDark ? const Color(0x24F59E0B) : const Color(0x18B45309),
      );
    }
    return switch (health) {
      AiKeyHealth.ready => AiHealthPalette(
        foreground: isDark ? const Color(0xFF4ADE80) : const Color(0xFF15803D),
        background: isDark ? const Color(0x2422C55E) : const Color(0x1615803D),
      ),
      AiKeyHealth.cooldown => AiHealthPalette(
        foreground: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
        background: isDark ? const Color(0x24F59E0B) : const Color(0x18B45309),
      ),
      AiKeyHealth.authError || AiKeyHealth.missingSecret => AiHealthPalette(
        foreground: isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C),
        background: isDark ? const Color(0x24EF4444) : const Color(0x14B91C1C),
      ),
      AiKeyHealth.disabled => AiHealthPalette(
        foreground: tokens.textSecondary,
        background: tokens.secondary,
      ),
    };
  }
}

IconData aiProviderIcon(AiProvider provider) {
  return switch (provider) {
    AiProvider.gemini => LucideIcons.sparkles,
    AiProvider.groq => LucideIcons.zap,
    AiProvider.openrouter => LucideIcons.server,
    AiProvider.openai => LucideIcons.cpu,
    AiProvider.anthropic => LucideIcons.layers,
  };
}

/// Compact 36x36 provider badge used inside grouped key priority rows.
class AiProviderIconBox extends StatelessWidget {
  const AiProviderIconBox({
    required this.provider,
    this.isLocal = false,
    super.key,
  });

  final AiProvider provider;
  final bool isLocal;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;

    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: tokens.iconBadgeBg,
        borderRadius: BorderRadius.circular(10),
        border: tokens.iconBadgeBorder.a > 0
            ? Border.all(color: tokens.iconBadgeBorder, width: 1)
            : null,
      ),
      child: Icon(
        isLocal ? LucideIcons.server : aiProviderIcon(provider),
        size: 16,
        color: tokens.accent,
      ),
    );
  }
}

/// Tiny tier pill (`Paid`, `Free`, `Local`) displayed on row line 2.
class AiTierPill extends StatelessWidget {
  const AiTierPill({required this.tier, super.key});

  final AiKeyTier tier;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final isDark = tokens.brightness == Brightness.dark;
    final (Color fg, Color bg) = switch (tier) {
      AiKeyTier.free => (
        isDark ? const Color(0xFF86EFAC) : const Color(0xFF166534),
        isDark ? const Color(0x1E22C55E) : const Color(0x12166534),
      ),
      AiKeyTier.paid => (
        isDark ? const Color(0xFFCBD5E1) : const Color(0xFF334155),
        tokens.secondary,
      ),
      AiKeyTier.local => (
        isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8),
        isDark ? const Color(0x1E3B82F6) : const Color(0x121D4ED8),
      ),
      AiKeyTier.unknown => (tokens.textSecondary, tokens.secondary),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(tokens.radiusPill),
      ),
      child: Text(
        tier.badgeLabel,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: fg,
          height: 1.15,
        ),
      ),
    );
  }
}

/// Compact live health status pill (`Ready`, `Paused 42s`, `Daily limit`, etc.).
class AiHealthPill extends StatelessWidget {
  const AiHealthPill({
    required this.health,
    required this.label,
    this.reason = AiCooldownReason.none,
    this.compact = false,
    super.key,
  });

  final AiKeyHealth health;
  final String label;
  final AiCooldownReason reason;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final palette = AiHealthPalette.forHealth(health, tokens, reason: reason);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 2.5 : 4,
      ),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(tokens.radiusPill),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: GoogleFonts.plusJakartaSans(
          fontSize: compact ? 10.5 : 11.5,
          fontWeight: FontWeight.w600,
          color: palette.foreground,
          fontFeatures: const [FontFeature.tabularFigures()],
          height: 1.15,
        ),
      ),
    );
  }
}
