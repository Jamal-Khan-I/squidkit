import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/liquid_tokens.dart';
import '../../../app/theme/theme_notifier.dart';
import '../../../core/widgets/ambient_aura_background.dart';
import '../../../core/widgets/tonal_card.dart';

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.liquid;

    return AmbientAuraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(tokens.spaceLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Spacer(),
                Text(
                  'Your quiet studio\nfor clear ideas.',
                  style: tokens.editorialDisplay(fontSize: 48),
                ),
                SizedBox(height: tokens.spaceMd),
                Text(
                  'Local-first drafting, visual carousels, planning, and imported analytics. Zero scraping, zero clutter.',
                  style: Theme.of(context).textTheme.bodyLarge
                      ?.copyWith(color: tokens.textSecondary, height: 1.5),
                ),
                SizedBox(height: tokens.spaceXl),
                TonalCard(
                  padding: EdgeInsets.all(tokens.spaceMd),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(tokens.radiusSmall),
                        child: Image.asset(
                          'assets/images/squidkit_icon.png',
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                        ),
                      ),
                      SizedBox(width: tokens.spaceMd),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Squidkit',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              'Stored privately on this device',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () async {
                      await ref
                          .read(themeNotifierProvider.notifier)
                          .setWelcomeCompleted(true);
                      if (!context.mounted) return;
                      context.go('/studio');
                    },
                    icon: const Icon(LucideIcons.arrowRight, size: 18),
                    label: const Text('Enter studio'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
