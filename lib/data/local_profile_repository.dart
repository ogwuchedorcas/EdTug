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

  @override
  Future<PlayerProfile?> load() async {
    return PlayerProfile.fromMap({
      'nickname': _prefs.getString(_nicknameKey),
      'avatarId': _prefs.getString(_avatarKey),
      'ageBracket': _prefs.getString(_ageKey),
    });
  }

  @override
  Future<void> save(PlayerProfile profile) async {
    final m = profile.toMap();
    await Future.wait([
      _prefs.setString(_nicknameKey, m['nickname']! as String),
      _prefs.setString(_avatarKey, m['avatarId']! as String),
      _prefs.setString(_ageKey, m['ageBracket']! as String),
      _prefs.setBool(_dirtyKey, true),
    ]);
  }

  @override
  Future<bool> needsSync() async => _prefs.getBool(_dirtyKey) ?? false;

  @override
  Future<void> markSynced() => _prefs.setBool(_dirtyKey, false);
}
