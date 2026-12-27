import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/widgets/liquid_glass_dock.dart';
import '../features/ai_engine/view/ai_keys_screen.dart';
import '../features/editor/view/draft_editor_screen.dart';
import '../features/plan/view/plan_screen.dart';
import '../features/pulse/view/pulse_screen.dart';
import '../features/settings/view/settings_screen.dart';
import '../features/studio/view/studio_screen.dart';
import '../features/visual_lab/view/visual_lab_screen.dart';
import '../features/welcome/view/welcome_screen.dart';
import 'theme/theme_notifier.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final goRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = ValueNotifier<int>(0);
  ref.onDispose(refreshNotifier.dispose);

  ref.listen<AsyncValue<AppAppearance>>(themeNotifierProvider, (
    previous,
    next,
  ) {
    final prevDone = previous?.value?.hasCompletedOnboarding;
    final nextDone = next.value?.hasCompletedOnboarding;
    if (prevDone != nextDone) {
      refreshNotifier.value++;
    }
  });

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/studio',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final appearanceAsync = ref.read(themeNotifierProvider);
      if (appearanceAsync.isLoading || !appearanceAsync.hasValue) {
        return null;
      }

      final hasCompleted = appearanceAsync.requireValue.hasCompletedOnboarding;
      final isOnWelcome = state.matchedLocation == '/welcome';
      final isReplay =
          state.extra is Map<Object?, Object?> &&
          (state.extra! as Map<Object?, Object?>)['replay'] == true;

      if (!hasCompleted && !isOnWelcome) {
        return '/welcome';
      }

      if (hasCompleted && isOnWelcome && !isReplay) {
        return '/studio';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/welcome',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/settings',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/settings/ai-keys',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AiKeysScreen(),
      ),
      GoRoute(
        path: '/studio/editor/new',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const DraftEditorScreen(draftId: null),
      ),
      GoRoute(
        path: '/studio/editor/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return DraftEditorScreen(draftId: id);
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _LiquidAppShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/studio',
                builder: (context, state) => const StudioScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/visuals',
                builder: (context, state) => const VisualLabScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/plan',
                builder: (context, state) => const PlanScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/pulse',
                builder: (context, state) => const PulseScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

class _LiquidAppShell extends StatelessWidget {
  const _LiquidAppShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          navigationShell,
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: LiquidGlassDock(
              currentIndex: navigationShell.currentIndex,
              onSelected: (index) {
                navigationShell.goBranch(
                  index,
                  initialLocation: index == navigationShell.currentIndex,
                );
              },
              onCreateTap: () {
                context.push('/studio/editor/new');
              },
            ),
          ),
        ],
      ),
    );
  }
}
