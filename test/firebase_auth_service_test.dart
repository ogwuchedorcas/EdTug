// The protected FirebaseAuthException constructor is the only way to fake one.
// ignore_for_file: invalid_use_of_protected_member
import 'package:edtug/core/services/auth_service.dart';
import 'package:edtug/data/firebase_auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

final _google = GoogleAuthProvider.credential(idToken: 'fake');

class _FakeUser extends Fake implements User {
  _FakeUser(this.uid, {this.linkError, this.linkMessage});

  @override
  final String uid;
  final String? linkError;
  final String? linkMessage;
  bool deleted = false;

  @override
  Future<UserCredential> linkWithCredential(AuthCredential credential) async {
    if (linkError != null) {
      throw FirebaseAuthException(code: linkError!, message: linkMessage);
    }
    return _FakeUserCredential();
  }

  @override
  Future<void> delete() async => deleted = true;
}

class _FakeUserCredential extends Fake implements UserCredential {}

class _FakeAuth extends Fake implements FirebaseAuth {
  _FakeAuth(this.currentUser, {this.offline = false});

  @override
  User? currentUser;
  final bool offline;

  @override
  Future<UserCredential> signInWithCredential(AuthCredential credential) async {
    if (offline) throw FirebaseAuthException(code: 'network-request-failed');
    currentUser = _FakeUser('google-uid');
    return _FakeUserCredential();
  }
}

FirebaseAuthService _service(_FakeAuth auth, {bool closeDialog = false}) =>
    FirebaseAuthService(auth, () async => closeDialog ? null : _google);

void main() {
  test('new Google account: linked, same uid', () async {
    final auth = _FakeAuth(_FakeUser('guest'));
    final result = await _service(auth).continueWithGoogle();
    expect(result, GoogleAuthResult.linked);
    expect(auth.currentUser!.uid, 'guest');
  });

  test('closing the Google dialog changes nothing', () async {
    final auth = _FakeAuth(_FakeUser('guest'));
    final result = await _service(auth, closeDialog: true).continueWithGoogle();
    expect(result, GoogleAuthResult.cancelled);
    expect(auth.currentUser!.uid, 'guest');
  });

  group('Google account that already has a uid', () {
    late _FakeUser guest;
    setUp(
      () => guest = _FakeUser('guest', linkError: 'credential-already-in-use'),
    );

    test('switch accepted: signed in to it', () async {
      final auth = _FakeAuth(guest);
      final result = await _service(
        auth,
      ).continueWithGoogle(confirmSwitch: ({required expired}) async => true);
      expect(result, GoogleAuthResult.signedInToExisting);
      expect(auth.currentUser!.uid, 'google-uid');
      // delete() would really hit the account signed in now.
      expect(guest.deleted, isFalse);
    });

    test('switch refused: still the guest', () async {
      final auth = _FakeAuth(guest);
      final result = await _service(
        auth,
      ).continueWithGoogle(confirmSwitch: ({required expired}) async => false);
      expect(result, GoogleAuthResult.cancelled);
      expect(auth.currentUser!.uid, 'guest');
      expect(guest.deleted, isFalse);
    });

    test('connection drops during the switch: still the guest', () async {
      final auth = _FakeAuth(guest, offline: true);
      await expectLater(
        _service(
          auth,
        ).continueWithGoogle(confirmSwitch: ({required expired}) async => true),
        throwsA(isA<FirebaseAuthException>()),
      );
      expect(auth.currentUser!.uid, 'guest');
      expect(guest.deleted, isFalse);
    });
  });

  group('the account saved on this phone no longer exists', () {
    for (final (code, message) in [
      ('unknown', 'An internal error has occurred. [ INVALID_REFRESH_TOKEN ]'),
      ('user-not-found', null),
      ('user-token-expired', null),
      ('invalid-user-token', null),
    ]) {
      test('$code: signs in with Google instead', () async {
        final auth = _FakeAuth(
          _FakeUser('gone', linkError: code, linkMessage: message),
        );
        bool? askedAsExpired;
        final result = await _service(auth).continueWithGoogle(
          confirmSwitch: ({required expired}) async {
            askedAsExpired = expired;
            return true;
          },
        );
        expect(result, GoogleAuthResult.signedInToExisting);
        expect(auth.currentUser!.uid, 'google-uid');
        expect(askedAsExpired, isTrue);
      });
    }

    test('player says no: nothing changes', () async {
      final auth = _FakeAuth(_FakeUser('gone', linkError: 'user-not-found'));
      final result = await _service(
        auth,
      ).continueWithGoogle(confirmSwitch: ({required expired}) async => false);
      expect(result, GoogleAuthResult.cancelled);
      expect(auth.currentUser!.uid, 'gone');
    });
  });

  test('a normal switch is not called expired', () async {
    final auth = _FakeAuth(
      _FakeUser('guest', linkError: 'credential-already-in-use'),
    );
    bool? askedAsExpired;
    await _service(auth).continueWithGoogle(
      confirmSwitch: ({required expired}) async {
        askedAsExpired = expired;
        return true;
      },
    );
    expect(askedAsExpired, isFalse);
  });

  test('an unknown error without that reason is still reported', () async {
    final auth = _FakeAuth(
      _FakeUser('guest', linkError: 'unknown', linkMessage: 'Odd'),
    );
    await expectLater(
      _service(auth).continueWithGoogle(),
      throwsA(isA<FirebaseAuthException>()),
    );
    expect(auth.currentUser!.uid, 'guest');
  });

  test('trying again when already on Google signs in', () async {
    final auth = _FakeAuth(
      _FakeUser('google-uid', linkError: 'provider-already-linked'),
    );
    final result = await _service(auth).continueWithGoogle();
    expect(result, GoogleAuthResult.signedInToExisting);
  });

  test('any other link error is reported, not treated as a switch', () async {
    final auth = _FakeAuth(_FakeUser('guest', linkError: 'user-disabled'));
    await expectLater(
      _service(auth).continueWithGoogle(),
      throwsA(isA<FirebaseAuthException>()),
    );
    expect(auth.currentUser!.uid, 'guest');
  });
}
