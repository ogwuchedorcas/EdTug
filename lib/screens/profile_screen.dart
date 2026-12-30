import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';

import '../core/models/player_profile.dart';
import '../core/models/study_progress.dart';
import '../providers/auth_providers.dart';
import '../providers/profile_providers.dart';
import '../providers/progress_provider.dart';
import '../providers/quota_provider.dart';
import '../theme/app_background.dart';
import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text.dart';
import '../widgets/avatar.dart';
import '../widgets/chunky_card.dart';
import '../widgets/google_button.dart';
import '../widgets/google_sign_in_flow.dart';
import '../widgets/primary_button.dart';
import '../widgets/settings_list.dart';
import '../widgets/sound_sheet.dart';
import '../widgets/tug_plus.dart';
import 'account_screen.dart';
import 'help_screen.dart';
import 'player_setup_screen.dart';

/// Frames 41 to 41e: the Profile tab, for guests and signed-in players.
class ProfileScreen extends ConsumerWidget {
  /// "Start a tug": the shell switches to the Study tab.
  final VoidCallback onPlay;
  const ProfileScreen({super.key, required this.onPlay});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).value;
    if (profile == null) return const SizedBox.shrink(); // just signed out
    final guest = ref.watch(isAnonymousProvider);
    final progress = ref.watch(progressProvider);
    final maxWidth = AppLayout.menuMaxWidth(context);

    void open(Widget screen) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

    return Scaffold(
      body: AppBackground(
        backdrop: AppBackdrop.decor,
        child: SingleChildScrollView(
          child: Column(
            children: [
              _Header(
                profile: profile,
                guest: guest,
                email: ref.read(authServiceProvider).email,
                maxWidth: maxWidth,
                onEdit: () => open(PlayerSetupScreen(editing: profile)),
              ),
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Your stats', style: AppText.subheading),
                        const SizedBox(height: 14),
                        if (guest)
                          const _GuestCard()
                        else if (progress.lastPlayedDay == null)
                          _NoMatchesCard(onPlay: onPlay)
                        else
                          _Stats(progress: progress),
                        const SizedBox(height: 14),
                        if (guest)
                          const _GuestPlanCard()
                        else
                          const _PlanCard(),
                        const SizedBox(height: 14),
                        const Text('Settings', style: AppText.subheading),
                        const SizedBox(height: 14),
                        SettingsList(
                          rows: [
                            SettingsRow(
                              emoji: '👤',
                              color: AppColors.skySoft,
                              title: 'Account',
                              caption: guest
                                  ? 'Google sign-in'
                                  : 'Sign out, delete account',
                              onTap: () => open(const AccountScreen()),
                            ),
                            SettingsRow(
                              emoji: '🔊',
                              color: AppColors.sunSoft,
                              title: 'Sound & motion',
                              caption: 'Sound effects, music, motion',
                              onTap: () => showSoundSheet(context),
                            ),
                            SettingsRow(
                              emoji: '💬',
                              color: AppColors.berrySoft,
                              title: 'Help & about',
                              caption: 'Contact us, privacy, version',
                              onTap: () => open(const HelpScreen()),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sky band: avatar, name, age group, Edit, and how the player is signed in.
class _Header extends StatelessWidget {
  final PlayerProfile profile;
  final bool guest;
  final String? email;
  final double maxWidth;
  final VoidCallback onEdit;

  const _Header({
    required this.profile,
    required this.guest,
    required this.email,
    required this.maxWidth,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final avatar = AvatarPicker.byId(profile.avatarId);
    return HeaderBand(
      color: AppColors.sky,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Profile', style: AppText.label),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: avatar.color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.borderStrong,
                            width: 3,
                          ),
                        ),
                        child: Text(
                          avatar.emoji,
                          style: const TextStyle(fontSize: 32),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Shrinks a long name instead of cutting it off.
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                profile.nickname,
                                style: AppText.title,
                                maxLines: 1,
                              ),
                            ),
                            const SizedBox(height: 4),
                            AppPill(
                              label:
                                  'Age '
                                  '${profile.ageBracket.label.replaceAll('-', '–')}',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      _EditButton(onTap: onEdit),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: guest
                        ? const Text('Not signed in', style: AppText.caption)
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const GoogleMark(size: 16),
                              const SizedBox(width: 8),
                              // One line that is cut short if it's too long.
                              Flexible(
                                child: Text.rich(
                                  TextSpan(
                                    text: 'Signed in with Google',
                                    children: [
                                      if (email != null)
                                        TextSpan(
                                          text: '  $email',
                                          style: AppText.caption,
                                        ),
                                    ],
                                  ),
                                  style: AppText.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EditButton extends StatelessWidget {
  final VoidCallback onTap;
  const _EditButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Edit profile',
      excludeSemantics: true,
      onTap: onTap,
      child: Container(
        height: 44,
        margin: const EdgeInsets.only(bottom: 4), // room for the shadow
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(color: AppColors.borderStrong, width: 2),
          boxShadow: AppShadows.chunky,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.full),
            onTap: onTap,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('✏️', style: TextStyle(fontSize: 14)),
                  SizedBox(width: 6),
                  Text('Edit', style: AppText.label),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The streak and the current goal, the same numbers as on Home.
class _Stats extends StatelessWidget {
  final StudyProgress progress;
  const _Stats({required this.progress});

  @override
  Widget build(BuildContext context) {
    final streak = progress.streakOn(DateTime.now());
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _StatCard(
              emoji: '🔥',
              value: '$streak ${streak == 1 ? 'day' : 'days'}',
              label: 'Day streak',
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _StatCard(
              emoji: '🎯',
              value: '${progress.goalDone} / ${progress.goalTarget}',
              label: 'Goal ${progress.goalNumber} · matches',
              fraction: progress.goalTarget == 0
                  ? 0
                  : progress.goalDone / progress.goalTarget,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String emoji;
  final String value;
  final String label;
  final double? fraction; // null = no bar
  const _StatCard({
    required this.emoji,
    required this.value,
    required this.label,
    this.fraction,
  });

  @override
  Widget build(BuildContext context) {
    return ChunkyCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Text(emoji, style: const TextStyle(fontSize: 24)),
          ),
          const SizedBox(height: 4),
          Text(value, style: AppText.heading),
          const SizedBox(height: 4),
          Text(label, style: AppText.caption),
          if (fraction != null) ...[
            const SizedBox(height: 4),
            ChunkyBar(fraction: fraction!, height: 12),
          ],
        ],
      ),
    );
  }
}

/// 41b: guests sign in to see their stats.
class _GuestCard extends ConsumerWidget {
  const _GuestCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ChunkyCard(
      color: AppColors.sunSoft,
      child: Column(
        children: [
          const Text(
            'Sign in to save your progress and see your stats',
            textAlign: TextAlign.center,
            style: AppText.bodyStrong,
          ),
          const SizedBox(height: 12),
          GoogleButton(onTap: () => saveProgressWithGoogle(context, ref)),
        ],
      ),
    );
  }
}

/// 41d: signed in, but no match finished yet.
class _NoMatchesCard extends StatelessWidget {
  final VoidCallback onPlay;
  const _NoMatchesCard({required this.onPlay});

  @override
  Widget build(BuildContext context) {
    return ChunkyCard(
      color: AppColors.sunSoft,
      child: Row(
        children: [
          SvgPicture.asset('assets/images/tugsy.svg', width: 84, height: 84),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('No matches yet', style: AppText.bodyStrong),
                const SizedBox(height: 2),
                const Text(
                  'Play your first tug and I\'ll remember it!',
                  style: AppText.caption,
                ),
                const SizedBox(height: 8),
                PrimaryButton(
                  label: 'Start a tug',
                  height: 44,
                  maxWidth: double.infinity,
                  onPressed: onPlay,
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// AI quizzes left this month. Yellow once they are used up (41e).
class _PlanCard extends ConsumerWidget {
  const _PlanCard();

  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July', //
    'August', 'September', 'October', 'November', 'December',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Null while loading or offline: then don't claim a number.
    final used = ref.watch(quizzesUsedProvider).value;
    final left = used == null
        ? null
        : (freeQuizzesPerMonth - used).clamp(0, freeQuizzesPerMonth);
    final usedUp = left == 0;
    // The server counts months in UTC. `% 12` turns December into January.
    final nextMonth = _months[DateTime.now().toUtc().month % 12];

    return _PlanCardFrame(
      color: usedUp ? AppColors.sunSoft : AppColors.surface,
      title: switch (left) {
        null => '$freeQuizzesPerMonth AI quizzes every month',
        0 => 'You\'ve used all $freeQuizzesPerMonth AI quizzes this month',
        _ => '$left of $freeQuizzesPerMonth AI quizzes left this month',
      },
      filled: left ?? freeQuizzesPerMonth,
      caption: usedUp
          ? 'You get $freeQuizzesPerMonth more on 1 $nextMonth.'
          : 'Resets on the 1st of every month.',
      button: usedUp ? 'Upgrade for more' : 'Upgrade to Tug+',
    );
  }
}

/// Guests can't make AI quizzes, so theirs says how to get them.
class _GuestPlanCard extends StatelessWidget {
  const _GuestPlanCard();

  @override
  Widget build(BuildContext context) => const _PlanCardFrame(
    color: AppColors.surface,
    title: '$freeQuizzesPerMonth free AI quizzes every month',
    filled: freeQuizzesPerMonth,
    caption: 'Sign in with Google to use them.',
    button: 'Upgrade to Tug+',
  );
}

class _PlanCardFrame extends StatelessWidget {
  final Color color;
  final String title;
  final int filled; // purple bars
  final String caption;
  final String button;
  const _PlanCardFrame({
    required this.color,
    required this.title,
    required this.filled,
    required this.caption,
    required this.button,
  });

  @override
  Widget build(BuildContext context) {
    return ChunkyCard(
      color: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppPill(label: 'Free plan', color: AppColors.skySoft),
          const SizedBox(height: 10),
          Text(title, style: AppText.bodyStrong),
          const SizedBox(height: 10),
          ExcludeSemantics(
            child: Row(
              children: [
                for (var i = 0; i < freeQuizzesPerMonth; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: ChunkyBar(
                      fraction: i < filled ? 1 : 0,
                      color: AppColors.grape,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(caption, style: AppText.caption),
          const SizedBox(height: 10),
          PrimaryButton(
            label: button,
            maxWidth: double.infinity,
            onPressed: () => showTugPlusSoon(context),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}
