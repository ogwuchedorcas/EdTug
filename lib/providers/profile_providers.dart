import 'package:edtug/data/firestore_profile_uploader.dart';
import 'package:edtug/providers/auth_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/models/player_profile.dart';
import '../core/repositories/profile_repository.dart';
import '../data/local_profile_repository.dart';

/// Overridden in main() with the real instance.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Override in main()'),
);

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => LocalProfileRepository(ref.watch(sharedPreferencesProvider)),
);

final profileUploaderProvider = Provider<FirestoreProfileUploader>(
  (ref) => FirestoreProfileUploader(),
);

class ProfileNotifier extends AsyncNotifier<PlayerProfile?> {
  @override
  Future<PlayerProfile?> build() => ref.read(profileRepositoryProvider).load();

  Future<void> save(PlayerProfile profile) async {
    await ref.read(profileRepositoryProvider).save(profile);
    state = AsyncData(profile);
  }

  /// Clears this phone's profile, which brings back the Welcome screen.
  Future<void> forget() async {
    await ref.read(profileRepositoryProvider).clear();
    state = const AsyncData(null);
  }

  /// Makes the phone and [uid]'s account agree.
  ///
  /// If the phone's profile belongs to a different account (or was never
  /// synced), the account's own profile wins: download first, and upload only
  /// if it has none. Otherwise upload any change made on this phone.
  Future<void> syncWith(String uid) async {
    final repo = ref.read(profileRepositoryProvider);
    final cloud = ref.read(profileUploaderProvider);
    // The player can switch accounts during any wait below; then this sync is
    // out of date and must not touch the phone.
    bool outOfDate() => ref.read(authServiceProvider).currentUid != uid;

    final sameAccount = await repo.ownerUid() == uid;
    if (!sameAccount) {
      final theirs = await cloud.fetch(uid);
      if (outOfDate()) return;
      if (theirs != null) {
        await repo.saveFromCloud(theirs, uid);
        state = AsyncData(theirs);
        return;
      }
    }

    final mine = await repo.load();
    if (mine == null) return;
    if (sameAccount && !await repo.needsSync()) return;
    await cloud.upload(uid, mine);
    if (outOfDate()) return;
    await repo.markSynced(uid);
    debugPrint('Profile: synced to Firestore for $uid');
  }
}

final profileSyncProvider = FutureProvider<void>((ref) async {
  final profile = await ref.watch(profileProvider.future);
  if (profile == null) return;

  final uid = await ref.watch(uidProvider.future);
  await ref.read(profileProvider.notifier).syncWith(uid);
});

final profileProvider = AsyncNotifierProvider<ProfileNotifier, PlayerProfile?>(
  ProfileNotifier.new,
);
