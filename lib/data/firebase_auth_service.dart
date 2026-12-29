import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/services/auth_service.dart';

class FirebaseAuthService implements AuthService {
  /// Tests pass their own [auth] and [askGoogle]; the app uses the defaults.
  FirebaseAuthService([
    FirebaseAuth? auth,
    Future<AuthCredential?> Function()? askGoogle,
  ]) : _auth = auth ?? FirebaseAuth.instance {
    _askGoogle = askGoogle ?? _showGoogleDialog;
  }

  final FirebaseAuth _auth;

  /// Returns null if the player closed the Google dialog.
  late final Future<AuthCredential?> Function() _askGoogle;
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

  Future<AuthCredential?> _showGoogleDialog() async {
    await _initGoogle();

    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }

    final idToken = account.authentication.idToken;
    if (idToken == null) throw StateError('Google returned no ID token');
    return GoogleAuthProvider.credential(idToken: idToken);
  }

  /// The account saved on this phone was deleted (an old guest cleaned up, for
  /// example) or never existed in this Firebase project. Trying again can
  /// never work. A disabled account is not one of these: that is a decision.
  static bool _accountIsGone(FirebaseAuthException e) =>
      const {
        'user-not-found',
        'user-token-expired',
        'invalid-user-token',
      }.contains(e.code) ||
      // Android reports this one only as "unknown", with the reason in the text.
      (e.message ?? '').contains('INVALID_REFRESH_TOKEN');

  @override
  Future<GoogleAuthResult> continueWithGoogle({
    ConfirmSwitch? confirmSwitch,
  }) async {
    final credential = await _askGoogle();
    if (credential == null) return GoogleAuthResult.cancelled;

    var signInWith = credential;
    final user = _auth.currentUser;
    if (user != null) {
      try {
        await user.linkWithCredential(credential);
        return GoogleAuthResult.linked;
      } on FirebaseAuthException catch (e) {
        // credential-already-in-use: this Google account has its own uid.
        // provider-already-linked: this phone is already on a Google account,
        // e.g. trying again after the profile download failed.
        // expired: the saved account is gone, so nothing can be linked to it.
        // Anything else is a real error.
        final expired = _accountIsGone(e);
        if (!expired &&
            e.code != 'credential-already-in-use' &&
            e.code != 'provider-already-linked') {
          rethrow;
        }
        if (confirmSwitch != null && !await confirmSwitch(expired: expired)) {
          return GoogleAuthResult.cancelled;
        }
        signInWith = e.credential ?? credential;
      }
    }

    // If this fails, the player is still signed in as the guest they were.
    // Never call user.delete() on the old guest here: the plugin deletes
    // whoever is signed in NOW, not the user object it is called on. Old
    // guests are left for a server-side clean-up.
    await _auth.signInWithCredential(signInWith);
    return GoogleAuthResult.signedInToExisting;
  }
}
