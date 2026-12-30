import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'profile_providers.dart';

/// Choices about this phone, not the player: they stay after signing out.
class AppSettings {
  final bool soundEffects;
  final bool music;
  final bool reduceMotion;

  const AppSettings({
    this.soundEffects = true,
    this.music = true,
    this.reduceMotion = false,
  });
}

class SettingsNotifier extends Notifier<AppSettings> {
  static const _soundKey = 'settings.soundEffects';
  static const _musicKey = 'settings.music';
  static const _motionKey = 'settings.reduceMotion';

  @override
  AppSettings build() => _load();

  AppSettings _load() {
    final prefs = ref.read(sharedPreferencesProvider);
    return AppSettings(
      soundEffects: prefs.getBool(_soundKey) ?? true,
      music: prefs.getBool(_musicKey) ?? true,
      reduceMotion: prefs.getBool(_motionKey) ?? false,
    );
  }

  void setSoundEffects(bool on) => _set(_soundKey, on);
  void setMusic(bool on) => _set(_musicKey, on);
  void setReduceMotion(bool on) => _set(_motionKey, on);

  void _set(String key, bool on) {
    ref.read(sharedPreferencesProvider).setBool(key, on);
    state = _load(); // the phone's copy already has the new value
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);
