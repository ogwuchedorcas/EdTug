import '../models/player_profile.dart';

abstract class ProfileRepository {
  /// The saved profile, or null if the player hasn't set one up yet.
  Future<PlayerProfile?> load();

  Future<void> save(PlayerProfile profile);

  /// True if the saved profile hasn't been uploaded since it last changed.
  Future<bool> needsSync();

  Future<void> markSynced();
}
