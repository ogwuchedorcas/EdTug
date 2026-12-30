enum GoogleAuthResult {
  cancelled, // the player closed the Google dialog
  linked, // Google attached to the current account, same uid
  signedInToExisting, // this Google account already had an account; we switched to it
}

/// Asks the player before another account takes over this phone.
/// [expired]: the account saved on this phone no longer exists, so we can't
/// tell yet whether the Google account already has a profile.
typedef ConfirmSwitch = Future<bool> Function({required bool expired});

/// The account saved on this phone no longer exists.
class AccountGoneException implements Exception {
  const AccountGoneException();
}

abstract class AuthService {
  /// The uid if someone is signed in, otherwise null.
  String? get currentUid;

  /// Signs in anonymously if nobody is signed in. Returns the uid.
  Future<String> ensureSignedIn();

  /// True while the player hasn't linked a real account yet.
  bool get isAnonymous;

  /// The Google account's email address, or null for a guest.
  String? get email;

  /// The sign-in pass our own server asks for, or null if nobody is signed
  /// in. [refresh] asks for a brand new one. Throws [AccountGoneException] if
  /// the account has been deleted.
  Future<String?> pass({bool refresh = false});

  /// Leaves the account. Nothing in it is deleted.
  Future<void> signOut();

  /// Links Google to the current account. If that Google account already
  /// belongs to another uid, or the current account no longer exists, signs in
  /// to the Google account instead.
  Future<GoogleAuthResult> continueWithGoogle({ConfirmSwitch? confirmSwitch});
}
