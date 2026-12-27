import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_theme.dart';
import '../../../app/theme/liquid_tokens.dart';
import '../../../core/auth/auth_notifier.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/auth/auth_state.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/frosted_snackbar.dart';
import '../viewmodel/welcome_controller.dart';
import 'wabi_light_welcome.dart';

/// Signature Light-Mode-only Welcome Screen orchestrator.
///
/// Always renders on warm porcelain `#FAF8F5` with dark editorial ink
/// `#18181B` even when the device or app theme is set to Dark Mode, while
/// preserving full Light/Dark theme switching inside `/studio` and `/settings`.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  static const Color _porcelain = Color(0xFFFAF8F5);

  late final AnimationController _dissolveController;

  VoidCallback? _childTickerRelease;
  bool _shaderActive = true;
  bool _exiting = false;

  @override
  void initState() {
    super.initState();
    _dissolveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(authNotifierProvider.notifier).ensureInitialized();
    });
  }

  Future<void> _handleGoogleTap() async {
    if (_exiting) return;

    final result = await ref
        .read(authNotifierProvider.notifier)
        .signInWithGoogle();
    if (!mounted) return;

    switch (result) {
      case AuthSignedIn():
        await _enterStudio();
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

  Future<void> _enterStudio() async {
    if (_exiting) return;
    setState(() => _exiting = true);
    AppHaptics.selection();
    ref.read(welcomeControllerProvider.notifier).beginEntering();

    // Play the 260ms Gaussian blur dissolve BEFORE persisting onboarding so
    // GoRouter's redirect listener does not cut the transition short.
    await _dissolveController.forward().orCancel.catchError((_) {});
    if (!mounted) return;

    await ref
        .read(welcomeControllerProvider.notifier)
        .persistOnboardingComplete();
    if (!mounted) return;

    _shaderActive = false;
    _childTickerRelease?.call();
    context.go('/studio');
  }

  @override
  void dispose() {
    _shaderActive = false;
    _childTickerRelease?.call();
    _dissolveController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);
    final lightTheme = Theme.of(context).copyWith(
      brightness: Brightness.light,
      extensions: [LiquidTokens.light(LiquidAccent.vermilion)],
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: squidkitSystemOverlayStyle(Brightness.light),
      child: Theme(
        data: lightTheme,
        child: Scaffold(
          backgroundColor: _porcelain,
          body: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedBuilder(
                animation: _dissolveController,
                builder: (context, child) {
                  final d = Curves.easeOutCubic.transform(
                    _dissolveController.value,
                  );
                  return Transform.scale(scale: 1.0 + d * 0.04, child: child);
                },
                child: WabiLightWelcome(
                  isGoogleBusy: authState.isBusy,
                  isExiting: _exiting,
                  shaderActive: _shaderActive,
                  onGoogleTap: _handleGoogleTap,
                  onOfflineTap: _enterStudio,
                  onReleaseControllers: (cb) => _childTickerRelease = cb,
                ),
              ),

              // Fixed full-screen 260ms Gaussian blur dissolve overlay on exit.
              AnimatedBuilder(
                animation: _dissolveController,
                builder: (context, _) {
                  final d = _dissolveController.value;
                  if (d <= 0.001) return const SizedBox.shrink();
                  final sigma = d * 20.0;
                  return Positioned.fill(
                    child: IgnorePointer(
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(
                          sigmaX: sigma,
                          sigmaY: sigma,
                        ),
                        child: ColoredBox(
                          color: _porcelain.withValues(alpha: d * 0.96),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
