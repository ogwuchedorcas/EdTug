import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/settings_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'chunky_switch.dart';
import 'primary_button.dart';
import 'settings_list.dart';

/// Frame 44. The choices are saved on this phone straight away. Nothing plays
/// sounds yet: the player will read [settingsProvider] once there are files.
Future<void> showSoundSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true, // as tall as it needs, even in landscape
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      side: BorderSide(color: AppColors.borderStrong, width: 3),
    ),
    builder: (_) => const _SoundSheet(),
  );
}

class _SoundSheet extends ConsumerWidget {
  const _SoundSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final change = ref.read(settingsProvider.notifier);
    // The phone's own setting, before ours is added to it (see main.dart).
    final phoneReduces = View.of(context)
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;

    Widget row(
      String emoji,
      String title,
      String caption,
      bool on,
      ValueChanged<bool>? onChanged,
    ) => MergeSemantics(
      child: Semantics(
        toggled: on,
        enabled: onChanged != null,
        child: SettingsRow(
          emoji: emoji,
          color: AppColors.sunSoft,
          title: title,
          caption: caption,
          padding: const EdgeInsets.symmetric(vertical: 12),
          trailing: ChunkySwitch(on: on),
          onTap: onChanged == null ? null : () => onChanged(!on),
        ),
      ),
    );

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.borderSubtle,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(height: 8),
            const Text('Sound & motion', style: AppText.heading),
            const SizedBox(height: 6),
            row(
              '🔊',
              'Sound effects',
              'Taps, pulls and cheers',
              settings.soundEffects,
              change.setSoundEffects,
            ),
            row(
              '🎵',
              'Music',
              'Background tunes',
              settings.music,
              change.setMusic,
            ),
            row(
              '🐢',
              'Reduce motion',
              phoneReduces
                  ? 'On, because of your phone\'s settings'
                  : 'Calmer menus. Matches still move',
              phoneReduces || settings.reduceMotion,
              phoneReduces ? null : change.setReduceMotion,
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: 'Done',
              maxWidth: double.infinity,
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}
