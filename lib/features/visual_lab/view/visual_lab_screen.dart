import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/liquid_tokens.dart';
import '../../../core/widgets/ambient_aura_background.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/frosted_pill.dart';

class VisualLabScreen extends ConsumerWidget {
  const VisualLabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.liquid;

    return AmbientAuraBackground(
      child: SafeArea(
        bottom: false,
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
                  Expanded(
                    child: Text(
                      'Visuals',
                      style: tokens.displayHeading(fontSize: 30),
                    ),
                  ),
                  FrostedPill(
                    padding: const EdgeInsets.all(10),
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
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  tokens.spaceMd,
                  tokens.spaceSm,
                  tokens.spaceMd,
                  120,
                ),
                children: const [
                  EmptyStateView(
                    icon: LucideIcons.layers,
                    title: 'No visual decks yet',
                    message: 'Carousels, diagrams, and exported image assets will appear here once you build your first slide deck.',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
