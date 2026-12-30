import 'dart:async';

import 'package:edtug/core/models/player_profile.dart';
import 'package:edtug/core/models/study_progress.dart';
import 'package:edtug/core/services/auth_service.dart';
import 'package:edtug/data/firestore_profile_uploader.dart';
import 'package:edtug/data/firestore_progress_store.dart';

PlayerProfile player(String name) => PlayerProfile(
  nickname: name,
  avatarId: 'a1',
  ageBracket: AgeBracket.adults,
);

/// The `users` collection, in memory.
class FakeCloud implements FirestoreProfileUploader {
  final docs = <String, PlayerProfile>{};
  final uploads = <String>[];
  bool offline = false;

  /// When set, downloads wait for it: lets a test switch accounts mid-way.
  Completer<void>? gate;

  @override
  Future<PlayerProfile?> fetch(String uid) async {
    if (offline) throw StateError('offline');
    final found = docs[uid];
    await gate?.future;
    return found;
  }

  @override
  Future<void> upload(String uid, PlayerProfile profile) async {
    if (offline) throw StateError('offline');
    uploads.add(uid);
    docs[uid] = profile;
  }
}

/// Every account's progress, in memory.
class FakeProgressStore implements FirestoreProgressStore {
  final docs = <String, StudyProgress>{};
  final uploads = <String>[];
  int fetches = 0;
  bool offline = false;

  /// When set, downloads / uploads wait for it.
  Completer<void>? fetchGate, uploadGate;

  @override
  Future<StudyProgress?> fetch(String uid) async {
    if (offline) throw StateError('offline');
    fetches++;
    final found = docs[uid];
    await fetchGate?.future;
    return found;
  }

  @override
  Future<void> upload(String uid, StudyProgress progress) async {
    if (offline) throw StateError('offline');
    uploads.add(uid);
    docs[uid] = progress;
    await uploadGate?.future;
  }
}

/// A guest whose Google account already belongs to 'google-uid'.
class FakeAuthService implements AuthService {
  FakeAuthService(this.currentUid);

  @override
  String? currentUid;
  int timesAsked = 0;
  bool expired = false; // the account saved on the phone is gone

  /// When set, the time between picking an account and Firebase's answer.
  Completer<void>? gate;

  @override
  bool get isAnonymous => currentUid != 'google-uid';

  @override
  String? get email => isAnonymous ? null : 'sam@example.com';

  /// Set when the account was deleted: a fresh pass can't be had any more.
  bool gone = false;

  @override
  Future<String?> pass({bool refresh = false}) async {
    if (gone && refresh) throw const AccountGoneException();
    return refresh ? 'new-pass' : 'old-pass';
  }

  @override
  Future<void> signOut() async => currentUid = null;

  @override
  Future<String> ensureSignedIn() async => currentUid ??= 'new-guest';

  @override
  Future<GoogleAuthResult> continueWithGoogle({
    ConfirmSwitch? confirmSwitch,
  }) async {
    await gate?.future;
    if (confirmSwitch != null) {
      timesAsked++;
      if (!await confirmSwitch(expired: expired))
        return GoogleAuthResult.cancelled;
    }
    currentUid = 'google-uid';
    return GoogleAuthResult.signedInToExisting;
  }
}
