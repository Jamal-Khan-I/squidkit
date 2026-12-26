import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'theme/app_theme.dart';
import 'theme/theme_notifier.dart';

class SquidkitApp extends ConsumerWidget {
  const SquidkitApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance =
        ref.watch(themeNotifierProvider).value ?? const AppAppearance();
    final router = ref.watch(goRouterProvider);

    return MaterialApp.router(
      title: 'Squidkit',
      debugShowCheckedModeBanner: false,
      themeMode: appearance.themeMode,
      theme: buildAppTheme(
        brightness: Brightness.light,
        accent: appearance.accent,
      ),
      darkTheme: buildAppTheme(
        brightness: Brightness.dark,
        accent: appearance.accent,
      ),
      routerConfig: router,
    );
  }
}
