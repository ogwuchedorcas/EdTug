import 'package:shared_preferences/shared_preferences.dart';

import '../core/models/player_profile.dart';
import '../core/repositories/profile_repository.dart';

class LocalProfileRepository implements ProfileRepository {
  LocalProfileRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _nicknameKey = 'profile.nickname';
  static const _avatarKey = 'profile.avatarId';
  static const _ageKey = 'profile.ageBracket';
  static const _dirtyKey = 'profile.dirty';
  static const _ownerKey = 'profile.ownerUid';

  @override
  Future<PlayerProfile?> load() async {
    return PlayerProfile.fromMap({
      'nickname': _prefs.getString(_nicknameKey),
      'avatarId': _prefs.getString(_avatarKey),
      'ageBracket': _prefs.getString(_ageKey),
    });
  }

  @override
  Future<void> save(PlayerProfile profile) => _write(profile, dirty: true);

  @override
  Future<void> saveFromCloud(PlayerProfile profile, String uid) =>
      _write(profile, dirty: false, owner: uid);

  Future<void> _write(
    PlayerProfile profile, {
    required bool dirty,
    String? owner,
  }) async {
    final m = profile.toMap();
    await Future.wait([
      _prefs.setString(_nicknameKey, m['nickname']! as String),
      _prefs.setString(_avatarKey, m['avatarId']! as String),
      _prefs.setString(_ageKey, m['ageBracket']! as String),
      _prefs.setBool(_dirtyKey, dirty),
      if (owner != null) _prefs.setString(_ownerKey, owner),
    ]);
  }

  @override
  Future<bool> needsSync() async => _prefs.getBool(_dirtyKey) ?? false;

  @override
  Future<String?> ownerUid() async => _prefs.getString(_ownerKey);

  @override
  Future<void> markSynced(String uid) async {
    await Future.wait([
      _prefs.setBool(_dirtyKey, false),
      _prefs.setString(_ownerKey, uid),
    ]);
  }

  @override
  Future<void> clear() => Future.wait([
    for (final key in [_nicknameKey, _avatarKey, _ageKey, _dirtyKey, _ownerKey])
      _prefs.remove(key),
  ]);
}
