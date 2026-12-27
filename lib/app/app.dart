import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router.dart';
import 'theme/app_theme.dart';
import 'theme/theme_notifier.dart';

/// Removes Android's Material 3 rubber-stretch overscroll distortion app-wide
/// and enforces crisp clamping scroll physics.
class SquidkitScrollBehavior extends MaterialScrollBehavior {
  const SquidkitScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const ClampingScrollPhysics();
  }
}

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
      scrollBehavior: const SquidkitScrollBehavior(),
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
