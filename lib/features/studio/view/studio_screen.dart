import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/liquid_tokens.dart';
import '../../../core/widgets/ambient_aura_background.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/frosted_pill.dart';
import '../../../core/widgets/tonal_card.dart';

class StudioScreen extends ConsumerWidget {
  const StudioScreen({super.key});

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
                      'Studio',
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
                children: [
                  EmptyStateView(
                    icon: LucideIcons.penTool,
                    title: 'Your writing studio is empty',
                    message: 'Drafts you create live locally on this device. Start with a blank note when you are ready to write.',
                    actionLabel: 'Open settings',
                    actionIcon: LucideIcons.slidersHorizontal,
                    onAction: () => context.push('/settings'),
                  ),
                  SizedBox(height: tokens.spaceMd),
                  Row(
                    children: [
                      Expanded(
                        child: TonalCard(
                          onTap: () => context.push(
                            '/welcome',
                            extra: const {'replay': true},
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                LucideIcons.sparkles,
                                size: 18,
                                color: tokens.accent,
                              ),
                              SizedBox(height: tokens.spaceSm + 2),
                              Text(
                                'Welcome view',
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(color: tokens.textPrimary),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(width: tokens.spaceSm + 4),
                      Expanded(
                        child: TonalCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('0', style: tokens.metricStyle()),
                              SizedBox(height: tokens.spaceXs),
                              Text(
                                'Saved drafts',
                                style: Theme.of(context).textTheme.labelMedium,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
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
