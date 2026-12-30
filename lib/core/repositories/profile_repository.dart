import '../models/player_profile.dart';

abstract class ProfileRepository {
  /// The saved profile, or null if the player hasn't set one up yet.
  Future<PlayerProfile?> load();

  /// Saves a change made on this phone; it still has to be uploaded.
  Future<void> save(PlayerProfile profile);

  /// Saves a profile downloaded from [uid]'s account: nothing to upload.
  Future<void> saveFromCloud(PlayerProfile profile, String uid);

  /// The account the profile on this phone was last synced with, or null if
  /// it has never been synced.
  Future<String?> ownerUid();

  /// True if the saved profile hasn't been uploaded since it last changed.
  Future<bool> needsSync();

  /// The profile on this phone now matches the one in [uid]'s account.
  Future<void> markSynced(String uid);

  /// Removes the profile from this phone (not from the account).
  Future<void> clear();
}
