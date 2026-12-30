import 'dart:convert';

import 'package:edtug/core/models/study_progress.dart';
import 'package:edtug/data/firestore_progress_store.dart';
import 'package:edtug/providers/auth_providers.dart';
import 'package:edtug/providers/profile_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final progressStoreProvider = Provider<FirestoreProgressStore>(
  (ref) => FirestoreProgressStore(),
);

/// Keeps [StudyProgress] on the phone (shared_preferences) first, so playing
/// offline works, and copies it to the player's account with [syncWith].
class ProgressNotifier extends Notifier<StudyProgress> {
  static const _key = 'study_progress_v1';
  static const _dirtyKey = 'study_progress.dirty';
  static const _ownerKey = 'study_progress.ownerUid';

  /// Set when the last finished match completed a goal; the result screen
  /// reads it. Cleared when a new match starts.
  int? justCompletedGoal;

  /// The account whose cloud copy we already looked at since the app started.
  String? _checkedUid;

  @override
  StudyProgress build() {
    final raw = ref.read(sharedPreferencesProvider).getString(_key);
    if (raw == null) return const StudyProgress();
    try {
      final json = jsonDecode(raw);
      if (json is Map<String, Object?>) return StudyProgress.fromJson(json);
    } catch (_) {
      // Unreadable: start fresh rather than crash.
    }
    return const StudyProgress();
  }

  /// A change made on this phone; it still has to be uploaded.
  void _save(StudyProgress next) {
    // Mark it before `state` changes, because that is what starts a sync.
    ref.read(sharedPreferencesProvider).setBool(_dirtyKey, true);
    _write(next);
  }

  void _write(StudyProgress next) {
    ref.read(sharedPreferencesProvider).setString(_key, _encode(next));
    state = next;
  }

  static String _encode(StudyProgress p) => jsonEncode(p.toJson());

  void matchStarted(LastStudied last) {
    justCompletedGoal = null;
    _save(state.withLastStudied(last));
  }

  void matchFinished() {
    final goal = state.goalNumber;
    final (next, completed) = state.recordFinishedMatch(DateTime.now());
    justCompletedGoal = completed ? goal : null;
    _save(next);
  }

  void setGoalTarget(int target) => _save(state.withGoalTarget(target));

  /// Clears this phone's progress. The account keeps its own copy.
  void forget() {
    final prefs = ref.read(sharedPreferencesProvider);
    for (final key in [_key, _dirtyKey, _ownerKey]) {
      prefs.remove(key);
    }
    justCompletedGoal = null;
    _checkedUid = null;
    state = const StudyProgress();
  }

  /// Makes the phone and [uid]'s account agree.
  ///
  /// - Progress from another account (or never synced): the account's own
  ///   progress wins; only if it has none does the phone's move over.
  /// - Same account, unsent changes: upload them.
  /// - Same account, nothing unsent: look once per app start for newer
  ///   progress from the player's other phone.
  Future<void> syncWith(String uid) async {
    final prefs = ref.read(sharedPreferencesProvider);
    final store = ref.read(progressStoreProvider);
    // The player can switch accounts during any wait below; then this sync is
    // out of date and must not touch the phone.
    bool outOfDate() => ref.read(authServiceProvider).currentUid != uid;
    bool unsent() =>
        prefs.getString(_ownerKey) == uid &&
        (prefs.getBool(_dirtyKey) ?? false);

    void markSynced() {
      prefs.setString(_ownerKey, uid);
      prefs.setBool(_dirtyKey, false);
    }

    if (!unsent()) {
      if (prefs.getString(_ownerKey) == uid && _checkedUid == uid) return;
      final theirs = await store.fetch(uid);
      if (outOfDate()) return;
      _checkedUid = uid;
      // Checked again: a match may have finished during the download.
      if (!unsent()) {
        if (theirs != null) {
          markSynced();
          if (_encode(theirs) != _encode(state)) _write(theirs);
          return;
        }
        if (_encode(state) == _encode(const StudyProgress())) {
          markSynced(); // nothing here either, so nothing to send
          return;
        }
        // The phone's progress now belongs to this account. Say so before the
        // upload, so a match finished during it isn't mistaken for another
        // account's and replaced by the older cloud copy.
        prefs.setString(_ownerKey, uid);
        prefs.setBool(_dirtyKey, true);
      }
    }

    final sent = state;
    await store.upload(uid, sent);
    // Something newer was saved meanwhile? Leave it marked as unsent.
    if (outOfDate() || !identical(state, sent)) return;
    markSynced();
    debugPrint('Progress: synced to Firestore for $uid');
  }
}

final progressProvider = NotifierProvider<ProgressNotifier, StudyProgress>(
  ProgressNotifier.new,
);

/// Syncs at app start, after each change, and when the account changes.
/// main.dart listens to it for as long as the app runs.
final progressSyncProvider = FutureProvider<void>((ref) async {
  ref.watch(progressProvider);
  final uid = await ref.watch(uidProvider.future);
  await ref.read(progressProvider.notifier).syncWith(uid);
});
