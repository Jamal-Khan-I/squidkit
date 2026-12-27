import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'auth_state.dart';

/// Exact snackbar copy surfaced when Firebase is not yet configured locally.
const String kFirebaseUnconfiguredMessage =
    'Local workspace active — connect Firebase to enable Google Sync';

/// Abstraction over optional Firebase / Google Sign-In for clean Riverpod DI & tests.
abstract interface class AuthService {
  bool get isConfigured;
  AuthUser? get currentUser;

  /// Safe, non-throwing initialization. Returns `true` when Firebase is ready.
  Future<bool> initialize();

  Future<AuthSignInResult> signInWithGoogle();

  Future<void> signOut();
}

/// Optional Firebase Auth + `google_sign_in` v7.x implementation.
///
/// Missing platform config (`google-services.json`, `GoogleService-Info.plist`,
/// or `firebase_options.dart`) is caught cleanly so Squidkit remains 100%
/// functional offline without crashing.
class FirebaseAuthService implements AuthService {
  bool _initialized = false;
  bool _isConfigured = false;
  bool _googleSignInInitialized = false;

  @override
  bool get isConfigured => _isConfigured;

  @override
  AuthUser? get currentUser {
    if (!_isConfigured) return null;
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;
      return _mapFirebaseUser(user);
    } on Object {
      return null;
    }
  }

  @override
  Future<bool> initialize() async {
    if (_initialized) return _isConfigured;
    _initialized = true;

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _isConfigured = Firebase.apps.isNotEmpty;
    } on FirebaseException {
      _isConfigured = false;
    } on PlatformException {
      _isConfigured = false;
    } on MissingPluginException {
      _isConfigured = false;
    } on UnsupportedError {
      _isConfigured = false;
    } on StateError {
      _isConfigured = false;
    } on Object {
      _isConfigured = false;
    }

    return _isConfigured;
  }

  @override
  Future<AuthSignInResult> signInWithGoogle() async {
    final ready = await initialize();
    if (!ready) {
      return const AuthFirebaseUnconfigured();
    }

    try {
      if (!_googleSignInInitialized) {
        await GoogleSignIn.instance.initialize();
        _googleSignInInitialized = true;
      }

      if (!GoogleSignIn.instance.supportsAuthenticate()) {
        return const AuthFailed(
          'Google sign-in is not supported on this platform yet.',
        );
      }

      final googleAccount = await GoogleSignIn.instance.authenticate();
      final idToken = googleAccount.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        return const AuthFailed(
          'Google did not return an identity token. Check OAuth configuration.',
        );
      }

      final credential = GoogleAuthProvider.credential(idToken: idToken);
      final userCredential = await FirebaseAuth.instance.signInWithCredential(
        credential,
      );
      final user = userCredential.user;
      if (user == null) {
        return const AuthFailed('Could not complete Firebase sign-in.');
      }
      return AuthSignedIn(_mapFirebaseUser(user));
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) {
        return const AuthCancelled();
      }
      return AuthFailed(
        error.description ?? 'Google sign-in could not be completed.',
      );
    } on FirebaseAuthException catch (error) {
      return AuthFailed(
        error.message ?? 'Authentication failed. Continuing offline.',
      );
    } on MissingPluginException {
      return const AuthFirebaseUnconfigured();
    } on PlatformException {
      return const AuthFirebaseUnconfigured();
    } on UnsupportedError {
      return const AuthFirebaseUnconfigured();
    } on Object {
      return const AuthFailed('Unable to sign in right now. Try again later.');
    }
  }

  @override
  Future<void> signOut() async {
    if (!_isConfigured) return;
    try {
      if (_googleSignInInitialized) {
        await GoogleSignIn.instance.signOut();
      }
      await FirebaseAuth.instance.signOut();
    } on Object {
      // Ignore sign-out errors on missing/torn-down platform channels.
    }
  }

  AuthUser _mapFirebaseUser(User user) {
    return AuthUser(
      uid: user.uid,
      displayName: user.displayName,
      email: user.email,
      photoUrl: user.photoURL,
    );
  }
}
