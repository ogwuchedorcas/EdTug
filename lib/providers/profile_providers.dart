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

class ProfileNotifier extends AsyncNotifier<PlayerProfile?> {
  @override
  Future<PlayerProfile?> build() => ref.read(profileRepositoryProvider).load();

  Future<void> save(PlayerProfile profile) async {
    await ref.read(profileRepositoryProvider).save(profile);
    state = AsyncData(profile);
  }

  /// Downloads users/{uid}, saves it on the phone, marks it synced.
  /// Returns false if the account has no saved profile.
  Future<bool> restoreFromCloud(String uid) async {
    final profile = await FirestoreProfileUploader().fetch(uid);
    if (profile == null) return false;
    final repo = ref.read(profileRepositoryProvider);
    await repo.save(profile);
    await repo.markSynced(); // it came from the cloud, so nothing to upload
    state = AsyncData(profile);
    return true;
  }
}

final profileSyncProvider = FutureProvider<void>((ref) async {
  final profile = await ref.watch(profileProvider.future);
  if (profile == null) return;

  final uid = await ref.watch(uidProvider.future);
  final repo = ref.read(profileRepositoryProvider);
  if (!await repo.needsSync()) return;

  await FirestoreProfileUploader().upload(uid, profile);
  await repo.markSynced();
  debugPrint('Profile: synced to Firestore for $uid');
});

final profileProvider = AsyncNotifierProvider<ProfileNotifier, PlayerProfile?>(
  ProfileNotifier.new,
);
