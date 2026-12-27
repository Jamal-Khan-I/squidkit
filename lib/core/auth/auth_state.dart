import 'package:flutter/foundation.dart';

/// User identity returned by optional Google Sign-In / Firebase Auth.
@immutable
class AuthUser {
  const AuthUser({
    required this.uid,
    this.displayName,
    this.email,
    this.photoUrl,
  });

  final String uid;
  final String? displayName;
  final String? email;
  final String? photoUrl;
}

/// Runtime status of optional cloud sync authentication.
enum AuthStatus { initializing, localOnly, unconfigured, signingIn, signedIn }

/// Explicit outcome of a Google Sign-In attempt.
sealed class AuthSignInResult {
  const AuthSignInResult();
}

final class AuthSignedIn extends AuthSignInResult {
  const AuthSignedIn(this.user);

  final AuthUser user;
}

final class AuthCancelled extends AuthSignInResult {
  const AuthCancelled();
}

final class AuthFirebaseUnconfigured extends AuthSignInResult {
  const AuthFirebaseUnconfigured();
}

final class AuthFailed extends AuthSignInResult {
  const AuthFailed(this.message);

  final String message;
}

/// Immutable auth state exposed by `authNotifierProvider`.
@immutable
class AuthState {
  const AuthState({
    this.status = AuthStatus.localOnly,
    this.user,
    this.isConfigured = false,
    this.errorMessage,
  });

  final AuthStatus status;
  final AuthUser? user;
  final bool isConfigured;
  final String? errorMessage;

  bool get isSignedIn => status == AuthStatus.signedIn && user != null;
  bool get isBusy => status == AuthStatus.signingIn;

  AuthState copyWith({
    AuthStatus? status,
    AuthUser? user,
    bool clearUser = false,
    bool? isConfigured,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      isConfigured: isConfigured ?? this.isConfigured,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
