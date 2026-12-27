import 'package:material_ui/material_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme/liquid_tokens.dart';
import 'frosted_pill.dart';

/// Displays a floating frosted Liquid Glass snackbar strictly outside scrollables.
void showFrostedSnackBar(
  BuildContext context, {
  required String message,
  IconData icon = LucideIcons.info,
  Duration duration = const Duration(seconds: 4),
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final tokens = context.liquid;

  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        padding: EdgeInsets.zero,
        margin: EdgeInsets.fromLTRB(
          tokens.spaceMd,
          0,
          tokens.spaceMd,
          tokens.spaceLg,
        ),
        duration: duration,
        content: FrostedPill(
          borderRadius: tokens.radiusLarge,
          padding: EdgeInsets.symmetric(
            horizontal: tokens.spaceMd,
            vertical: 14,
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: tokens.accent),
              SizedBox(width: tokens.spaceSm + 4),
              Expanded(
                child: Text(
                  message,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w500,
                    height: 1.32,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
}
