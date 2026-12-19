enum GoogleAuthResult {
  cancelled, // the player closed the Google dialog
  linked, // Google attached to the current account, same uid
  signedInToExisting, // this Google account already had an account; we switched to it
}

abstract class AuthService {
  /// The uid if someone is signed in, otherwise null.
  String? get currentUid;

  /// Signs in anonymously if nobody is signed in. Returns the uid.
  Future<String> ensureSignedIn();

  /// True while the player hasn't linked a real account yet.
  bool get isAnonymous;

  /// Links Google to the current account. If that Google account already
  /// belongs to another uid, signs in to that account instead.
  Future<GoogleAuthResult> continueWithGoogle({
    Future<bool> Function()? confirmSwitch,
  });
}
