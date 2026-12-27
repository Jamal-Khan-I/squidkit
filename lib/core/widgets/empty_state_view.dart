import 'package:material_ui/material_ui.dart';

import '../../app/theme/liquid_tokens.dart';
import 'tonal_card.dart';

/// Intentional Day-1 empty state used across every screen when Drift returns zero rows.
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.actionIcon,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final IconData? actionIcon;

  @override
  Widget build(BuildContext context) {
    final tokens = context.liquid;
    final theme = Theme.of(context);

    return TonalCard(
      padding: EdgeInsets.all(tokens.spaceLg),
      borderRadius: tokens.radiusLarge,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: tokens.iconBadgeBg,
              borderRadius: BorderRadius.circular(tokens.radiusSmall + 2),
              border: tokens.iconBadgeBorder.a > 0
                  ? Border.all(color: tokens.iconBadgeBorder, width: 1)
                  : null,
            ),
            child: Icon(icon, size: 22, color: tokens.accent),
          ),
          SizedBox(height: tokens.spaceMd + 4),
          Text(
            title,
            style: theme.textTheme.titleLarge?.copyWith(
              letterSpacing: -0.4,
              color: tokens.textPrimary,
            ),
          ),
          SizedBox(height: tokens.spaceSm),
          Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(
              height: 1.48,
              color: tokens.textSecondary,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            SizedBox(height: tokens.spaceLg),
            FilledButton.icon(
              onPressed: onAction,
              icon: actionIcon == null
                  ? const SizedBox.shrink()
                  : Icon(actionIcon, size: 18),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
