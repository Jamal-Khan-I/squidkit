import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_service.dart';
import 'auth_state.dart';

final authServiceProvider = Provider<AuthService>((ref) {
  return FirebaseAuthService();
});

class AuthNotifier extends Notifier<AuthState> {
  bool _initializeStarted = false;

  @override
  AuthState build() {
    final service = ref.watch(authServiceProvider);
    final user = service.currentUser;
    if (user != null) {
      return AuthState(
        status: AuthStatus.signedIn,
        user: user,
        isConfigured: service.isConfigured,
      );
    }
    return AuthState(
      status: service.isConfigured
          ? AuthStatus.localOnly
          : AuthStatus.unconfigured,
      isConfigured: service.isConfigured,
    );
  }

  /// Lazily initializes Firebase without blocking first paint or crashing.
  Future<void> ensureInitialized() async {
    if (_initializeStarted) return;
    _initializeStarted = true;

    final service = ref.read(authServiceProvider);
    final configured = await service.initialize();
    if (!ref.mounted) return;

    final user = service.currentUser;
    if (user != null) {
      state = AuthState(
        status: AuthStatus.signedIn,
        user: user,
        isConfigured: configured,
      );
    } else {
      state = AuthState(
        status: configured ? AuthStatus.localOnly : AuthStatus.unconfigured,
        isConfigured: configured,
      );
    }
  }

  Future<AuthSignInResult> signInWithGoogle() async {
    if (state.isBusy) {
      return const AuthCancelled();
    }

    final previous = state;
    state = state.copyWith(status: AuthStatus.signingIn, clearError: true);

    final service = ref.read(authServiceProvider);
    final result = await service.signInWithGoogle();
    if (!ref.mounted) return result;

    switch (result) {
      case AuthSignedIn(:final user):
        state = AuthState(
          status: AuthStatus.signedIn,
          user: user,
          isConfigured: true,
        );
      case AuthCancelled():
        state = previous.copyWith(
          status: service.isConfigured
              ? AuthStatus.localOnly
              : AuthStatus.unconfigured,
          isConfigured: service.isConfigured,
          clearError: true,
        );
      case AuthFirebaseUnconfigured():
        state = const AuthState(
          status: AuthStatus.unconfigured,
          isConfigured: false,
        );
      case AuthFailed(:final message):
        state = AuthState(
          status: service.isConfigured
              ? AuthStatus.localOnly
              : AuthStatus.unconfigured,
          isConfigured: service.isConfigured,
          errorMessage: message,
        );
    }

    return result;
  }

  Future<void> signOut() async {
    final service = ref.read(authServiceProvider);
    await service.signOut();
    if (!ref.mounted) return;

    state = AuthState(
      status: service.isConfigured
          ? AuthStatus.localOnly
          : AuthStatus.unconfigured,
      isConfigured: service.isConfigured,
    );
  }
}

final authNotifierProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);
