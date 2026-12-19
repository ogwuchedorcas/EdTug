import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/services/auth_service.dart';

class FirebaseAuthService implements AuthService {
  FirebaseAuthService([FirebaseAuth? auth])
    : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;
  bool _googleReady = false;

  @override
  String? get currentUid => _auth.currentUser?.uid;

  @override
  bool get isAnonymous => _auth.currentUser?.isAnonymous ?? false;

  @override
  Future<String> ensureSignedIn() async {
    final existing = _auth.currentUser;
    if (existing != null) return existing.uid; // returning player: no network
    final cred = await _auth.signInAnonymously();
    return cred.user!.uid;
  }

  Future<void> _initGoogle() async {
    if (_googleReady) return;
    // On Android, google-services.json supplies the IDs.
    await GoogleSignIn.instance.initialize();
    _googleReady = true;
  }

  @override
  Future<GoogleAuthResult> continueWithGoogle({
    Future<bool> Function()? confirmSwitch,
  }) async {
    await _initGoogle();

    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return GoogleAuthResult.cancelled;
      }
      rethrow;
    }

    final idToken = account.authentication.idToken;
    if (idToken == null) throw StateError('Google returned no ID token');
    final credential = GoogleAuthProvider.credential(idToken: idToken);

    final user = _auth.currentUser;
    if (user != null) {
      try {
        await user.linkWithCredential(credential);
        return GoogleAuthResult.linked;
      } on FirebaseAuthException catch (e) {
        // Anything other than "already has an account" is a real error.
        if (e.code != 'credential-already-in-use') rethrow;
        if (confirmSwitch != null && !await confirmSwitch()) {
          return GoogleAuthResult.cancelled;
        }
        final existing = e.credential ?? credential;
        await _discardAnonymousUser(user);
        await _auth.signInWithCredential(existing);
        return GoogleAuthResult.signedInToExisting;
      }
    }

    await _auth.signInWithCredential(credential);
    return GoogleAuthResult.signedInToExisting;
  }

  /// The phone's temporary account is about to be replaced by the player's
  /// real one, so delete it instead of leaving an orphan in the user list.
  Future<void> _discardAnonymousUser(User user) async {
    if (!user.isAnonymous) return;
    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      // e.g. requires-recent-login: not worth failing the restore over.
      debugPrint('Auth: could not delete anonymous user: ${e.code}');
    }
  }
}
