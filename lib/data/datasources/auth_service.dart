import 'package:equatable/equatable.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Immutable profile metadata for an authenticated non-anonymous user.
class AuthUserInfo extends Equatable {
  const AuthUserInfo({
    required this.uid,
    required this.email,
    this.displayName,
    this.photoUrl,
    this.providerId = 'google.com',
  });

  final String uid;
  final String email;
  final String? displayName;
  final String? photoUrl;
  final String providerId;

  String get displayLabel {
    final name = displayName?.trim() ?? '';
    if (name.isNotEmpty) return name;
    return email;
  }

  @override
  List<Object?> get props => [uid, email, displayName, photoUrl, providerId];
}

abstract interface class AuthService {
  AuthUserInfo? get currentUser;

  Stream<AuthUserInfo?> get authStateChanges;

  /// Restores any existing non-anonymous Google session and revokes legacy
  /// anonymous sessions so unauthenticated/anonymous abuse is blocked.
  Future<AuthUserInfo?> initializeAndRestore();

  /// Forces interactive Google account sign-in backed by Firebase Auth.
  Future<AuthUserInfo> signInWithGoogle();

  Future<void> signOut();
}

/// Production Firebase Auth + Google Sign-In (7.2+) implementation.
class FirebaseAuthService implements AuthService {
  FirebaseAuthService([this._firebaseAuth]);

  static const String _optionalServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );

  final FirebaseAuth? _firebaseAuth;
  bool _googleSignInInitialized = false;

  FirebaseAuth get _auth => _firebaseAuth ?? FirebaseAuth.instance;

  AuthUserInfo? _mapFirebaseUser(User? user) {
    if (user == null || user.isAnonymous) return null;
    final hasGoogle = user.providerData.any(
      (p) => p.providerId == 'google.com',
    );
    return AuthUserInfo(
      uid: user.uid,
      email: (user.email ?? '').trim(),
      displayName: user.displayName,
      photoUrl: user.photoURL,
      providerId: hasGoogle ? 'google.com' : 'firebase',
    );
  }

  @override
  AuthUserInfo? get currentUser => _mapFirebaseUser(_auth.currentUser);

  @override
  Stream<AuthUserInfo?> get authStateChanges =>
      _auth.authStateChanges().map(_mapFirebaseUser);

  Future<void> _ensureGoogleInitialized() async {
    if (kIsWeb || _googleSignInInitialized) return;
    await GoogleSignIn.instance.initialize(
      serverClientId: _optionalServerClientId.trim().isNotEmpty
          ? _optionalServerClientId.trim()
          : null,
    );
    _googleSignInInitialized = true;
  }

  @override
  Future<AuthUserInfo?> initializeAndRestore() async {
    final existing = _auth.currentUser;
    if (existing != null && existing.isAnonymous) {
      // Phase 1 security policy: purge any prior anonymous session.
      await _auth.signOut();
      return null;
    }
    await _ensureGoogleInitialized();
    return _mapFirebaseUser(_auth.currentUser);
  }

  @override
  Future<AuthUserInfo> signInWithGoogle() async {
    try {
      UserCredential cred;
      if (kIsWeb) {
        cred = await _auth.signInWithPopup(GoogleAuthProvider());
      } else {
        await _ensureGoogleInitialized();
        final account = await GoogleSignIn.instance.authenticate();
        final idToken = account.authentication.idToken;
        if (idToken == null || idToken.isEmpty) {
          throw StateError(
            'Google Sign-In did not return an ID token. Check Firebase OAuth Web Client ID & SHA-1.',
          );
        }
        final credential = GoogleAuthProvider.credential(idToken: idToken);
        cred = await _auth.signInWithCredential(credential);
      }

      final mapped = _mapFirebaseUser(cred.user);
      if (mapped == null) {
        throw StateError('Signed-in Google session could not be verified.');
      }
      return mapped;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw StateError('Google sign-in was canceled.');
      }
      if (e.code == GoogleSignInExceptionCode.clientConfigurationError) {
        throw StateError(
          'Google Sign-In is not configured yet for this app. Enable Google Sign-In & add Android SHA-1 in Firebase Console.',
        );
      }
      throw StateError(
        e.description?.trim().isNotEmpty == true
            ? e.description!.trim()
            : 'Google Sign-In failed (${e.code.name}).',
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'operation-not-allowed') {
        throw StateError(
          'Enable Google Sign-In in Firebase Console -> Authentication -> Sign-in method.',
        );
      }
      throw StateError(e.message ?? 'Firebase authentication failed.');
    }
  }

  @override
  Future<void> signOut() async {
    if (!kIsWeb && _googleSignInInitialized) {
      await GoogleSignIn.instance.signOut();
    }
    await _auth.signOut();
  }
}
