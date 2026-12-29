import 'dart:math';

import 'package:edtug/core/models/match_mode.dart';
import 'package:edtug/core/models/study_progress.dart';
import 'package:edtug/core/models/subject.dart';
import 'package:edtug/core/models/topic.dart';
import 'package:edtug/providers/content_provider.dart';
import 'package:edtug/providers/progress_provider.dart';
import 'package:edtug/providers/quiz_providers.dart';
import 'package:edtug/screens/mode_screen.dart';
import 'package:edtug/theme/subject_style.dart';
import 'package:animations/animations.dart';
import 'package:edtug/theme/app_motion.dart';
import 'package:edtug/widgets/app_chip.dart';
import 'package:edtug/widgets/entrance.dart';
import 'package:edtug/widgets/tugsy_rive.dart';
import 'package:edtug/core/services/auth_service.dart';
import 'package:edtug/providers/auth_providers.dart';
import 'package:edtug/screens/online_hub_screen.dart';
import 'package:edtug/screens/sign_in_screen.dart';
import 'package:edtug/screens/subjects_screen.dart';
import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_layout.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/avatar.dart';
import 'package:edtug/widgets/google_sign_in_flow.dart';
import 'package:edtug/widgets/mode_tile.dart';
import 'package:edtug/widgets/secondary_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/profile_providers.dart';

/// Frame 04 Home: the sky hero (greeting, streak, Tugsy, PLAY), the mode
/// tiles, the goal card and "Continue studying". The points pill is left out.
class HomeScreen extends ConsumerStatefulWidget {
  /// PLAY: the shell switches to the Study tab (mode chosen after a topic).
  final VoidCallback onPlay;
  const HomeScreen({super.key, required this.onPlay});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  /// What Tugsy says in the speech bubble: one picked at random each visit,
  /// and tapping the bubble shows another.
  static const _tugsyLines = [
    'I never forget a fact — can you beat me today?',
    'Did you know? Octopuses have three hearts.',
    'Did you know? Bananas are berries, but strawberries are not.',
    'Did you know? Venus is hotter than Mercury, even though Mercury is '
        'closer to the Sun.',
    'Did you know? A group of flamingos is called a flamboyance.',
    'Did you know? The equals sign was invented in 1557 by Robert Recorde, '
        'who was tired of writing "is equal to".',
  ];

  final _random = Random();
  late int _line = _random.nextInt(_tugsyLines.length);

  /// Another line, never the same one twice in a row.
  void _nextLine() => setState(() {
    final next = _random.nextInt(_tugsyLines.length - 1);
    _line = next >= _line ? next + 1 : next;
  });

  bool _busy = false;

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _google() async {
    if (_busy) return; // ignore double taps
    _busy = true;
    try {
      final result = await continueWithGoogleFlow(context, ref);
      if (!mounted) return;
      switch (result) {
        case GoogleAuthResult.cancelled:
          return; // stay on the sign-in page
        case GoogleAuthResult.linked:
          Navigator.of(context).pop(); // close the sign-in page
          _snack('Progress saved');
        case GoogleAuthResult.signedInToExisting:
          Navigator.of(context).pop();
          _snack('Welcome back!');
      }
    } on ProfileRestoreException catch (e) {
      debugPrint('Profile restore failed: $e');
      if (!mounted) return;
      Navigator.of(context).pop();
      _snack('Signed in. We will load your profile when you are back online.');
    } catch (e) {
      debugPrint('Google sign-in failed: $e');
      if (mounted) _snack('Could not sign in. Please try again.');
    } finally {
      _busy = false;
    }
  }

  void _push(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  /// The Mode screen "Continue studying" opens, worked out when tapped.
  Widget? _continueTarget;

  /// A card that grows into the page it opens ("container transform").
  /// [card] gets the open function to call on tap. The container draws
  /// the card's colour, rounded shape and chunky shadow itself, so the
  /// card inside must be "flat". With animations off, it's a plain push.
  Widget _growInto({
    required Color color,
    required Widget Function(VoidCallback open) card,
    required Widget Function() page,
  }) {
    if (AppMotion.reduced(context)) return card(() => _push(page()));
    return Padding(
      padding: const EdgeInsets.only(bottom: 4), // room for the shadow
      child: OpenContainer(
        tappable: false, // the card's own InkWell calls open
        transitionDuration: AppMotion.page,
        closedColor: color,
        openColor: AppColors.canvas,
        closedElevation: 0,
        openElevation: 0,
        closedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ModeTile.radius),
        ),
        closedShadows: AppShadows.chunky,
        closedBuilder: (context, open) => card(open),
        openBuilder: (context, _) => page(),
      ),
    );
  }

  /// "Continue studying": straight to the Mode screen for that topic or
  /// notes set.
  /// [open] grows the card into the Mode screen; without it, a plain push.
  Future<void> _continue(LastStudied last, [VoidCallback? open]) async {
    if (_busy) return;
    _busy = true;
    try {
      final subjects = await ref.read(subjectsProvider.future);
      Subject? subject;
      for (final s in subjects) {
        if (s.id == last.subjectId) subject = s;
      }
      if (last.isNotes) {
        final sets = await ref.read(setsProvider.future);
        final set = _firstWhere(sets, (x) => x.id == last.topicId);
        if (set == null || set.questions.isEmpty) {
          _snack('That notes set is no longer available.');
          return;
        }
        subject ??= Subject.forNotes(set.subject, subjects);
        if (!mounted) return;
        _show(
          open,
          ModeScreen(
            subject: subject,
            topic: Topic(
              id: set.id,
              subjectId: set.subject,
              name: set.name,
              order: 0,
              questionCount: set.questions.length,
              contentVersion: 1,
            ),
            questions: set.questions,
          ),
        );
      } else {
        final topics = subject == null
            ? const <Topic>[]
            : await ref.read(topicsProvider(subject.id).future);
        final topic = _firstWhere(topics, (t) => t.id == last.topicId);
        if (subject == null || topic == null) {
          _snack('That topic is no longer available.');
          return;
        }
        if (!mounted) return;
        _show(open, ModeScreen(subject: subject, topic: topic));
      }
    } catch (e) {
      debugPrint('Continue studying failed: $e');
      if (mounted) _snack('Could not open it. Please try again.');
    } finally {
      _busy = false;
    }
  }

  void _show(VoidCallback? open, Widget screen) {
    if (open == null) return _push(screen);
    setState(() => _continueTarget = screen);
    open();
  }

  /// Tap the goal card: pick a different size for the current goal.
  Future<void> _changeGoal(StudyProgress progress) async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Goal ${progress.goalNumber}', style: AppText.heading),
              const SizedBox(height: 4),
              Text(
                progress.goalDone == 0
                    ? 'How many matches do you want to finish?'
                    : 'You\'ve finished ${progress.goalDone}. '
                          'How many matches for this goal?',
                style: AppText.bodyMuted,
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final n in progress.targetChoices)
                    AppChip(
                      label: '$n matches',
                      selected: n == progress.goalTarget,
                      onTap: () => Navigator.pop(ctx, n),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) {
      ref.read(progressProvider.notifier).setGoalTarget(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref
        .watch(profileProvider)
        .when(data: (p) => p, loading: () => null, error: (_, _) => null);
    final avatar = me == null
        ? AvatarPicker.options.first
        : AvatarPicker.byId(me.avatarId);
    final showSave = ref.watch(isAnonymousProvider) && me != null;
    final progress = ref.watch(progressProvider);
    final last = progress.lastStudied;
    final subjects = ref.watch(subjectsProvider).value;
    final lastSubject = last == null
        ? null
        : _firstWhere(subjects, (s) => s.id == last.subjectId);
    final maxWidth = AppLayout.menuMaxWidth(context);

    return Scaffold(
      body: AppBackground(
        backdrop: AppBackdrop.decor,
        child: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Entrances (play once): the hero settles in from just
                  // above, then the cards rise one after another.
                  Entrance(
                    from: const Offset(0, -0.04),
                    child: _Hero(
                    line: _tugsyLines[_line],
                    onBubbleTap: _nextLine,
                    emoji: avatar.emoji,
                    avatarColor: avatar.color,
                    name: me?.nickname ?? 'there',
                    streak: progress.streakOn(DateTime.now()),
                    onPlay: widget.onPlay,
                  ),
                  ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Entrance(
                          delay: Duration(milliseconds: 80),
                          child: Text(
                            'How do you want to tug?',
                            style: AppText.subheading,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Entrance(
                                delay: const Duration(milliseconds: 140),
                                child: _growInto(
                                  color: AppColors.playerOne,
                                  card: (open) =>
                                      ModeTile.friend(onTap: open, flat: true),
                                  page: () => const SubjectsScreen(
                                    mode: MatchMode.local,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Entrance(
                                delay: const Duration(milliseconds: 200),
                                child: _growInto(
                                  color: AppColors.playerTwo,
                                  card: (open) =>
                                      ModeTile.tugsy(
                                        onTap: open,
                                        flat: true,
                                      ),
                                  page: () =>
                                      const SubjectsScreen(mode: MatchMode.ai),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Entrance(
                                delay: const Duration(milliseconds: 260),
                                child: _growInto(
                                  color: AppColors.grass,
                                  card: (open) =>
                                      ModeTile.online(onTap: open, flat: true),
                                  page: () => const OnlineHubScreen(),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Entrance(
                          delay: const Duration(milliseconds: 320),
                          child: _GoalCard(
                            progress: progress,
                            onTap: () => _changeGoal(progress),
                          ),
                        ),
                        if (last != null) ...[
                          const SizedBox(height: 12),
                          Entrance(
                            delay: const Duration(milliseconds: 380),
                            child: _growInto(
                              color: AppColors.grapeSoft,
                              card: (open) => _ContinueCard(
                                last: last,
                                iconKey: lastSubject?.iconKey,
                                flat: true,
                                onTap: () => _continue(last, open),
                              ),
                              page: () =>
                                  _continueTarget ?? const SizedBox.shrink(),
                            ),
                          ),
                        ],
                        if (showSave) ...[
                          const SizedBox(height: 12),
                          Entrance(
                            delay: const Duration(milliseconds: 440),
                            child: _SaveProgressCard(
                              onTap: () => _push(
                                SignInScreen(onGoogle: _google),
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 32),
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

/// The sky-blue block at the top, rounded at the bottom.
class _Hero extends StatelessWidget {
  final String line;
  final VoidCallback onBubbleTap;
  final String emoji;
  final Color avatarColor;
  final String name;
  final int streak;
  final VoidCallback onPlay;

  const _Hero({
    required this.line,
    required this.onBubbleTap,
    required this.emoji,
    required this.avatarColor,
    required this.name,
    required this.streak,
    required this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    return HeaderBand(
      color: AppColors.sky,
      radius: 40,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            children: [
              // Top bar
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: avatarColor,
                      shape: BoxShape.circle,
                    ),
                    child: Text(emoji, style: const TextStyle(fontSize: 22)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Hey, $name!',
                      style: AppText.heading,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _StatPill(emoji: '🔥', value: '$streak'),
                ],
              ),
              const SizedBox(height: 12),
              // Speech bubble (tap for another line)
              GestureDetector(
                onTap: onBubbleTap,
                child: Container(
                width: 260,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.borderStrong, width: 3),
                  boxShadow: AppShadows.chunky,
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    line,
                    key: ValueKey(line),
                    style: AppText.bodyStrong,
                  ),
                ),
              ),
              ),
              const SizedBox(height: 12),
              // Animated Tugsy, "Home" pose, at its Figma size (frame 04).
              const TugsyRive(pose: TugsyPose.home, width: 235, height: 211),
              const SizedBox(height: 12),
              _PlayButton(onTap: onPlay),
              const SizedBox(height: 4), // the shadow
            ],
          ),
        ),
      ),
    );
  }
}

/// v3 "Big button/PLAY": taller than a normal button, with an emoji.
class _PlayButton extends StatelessWidget {
  final VoidCallback onTap;
  const _PlayButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 340),
      child: Container(
        height: 64,
        decoration: BoxDecoration(
          color: AppColors.sun,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.borderStrong, width: 3),
          boxShadow: AppShadows.chunky,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('🎮', style: TextStyle(fontSize: 24)),
                SizedBox(width: 10),
                Text('PLAY', style: AppText.heading),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shown only to guests: link Google so the profile survives a new phone.
/// Not in frame 04; styled like the v3 white cards until Profile exists.
class _SaveProgressCard extends StatelessWidget {
  final VoidCallback onTap;
  const _SaveProgressCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderStrong, width: 3),
        boxShadow: AppShadows.chunky,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Keep your progress safe', style: AppText.bodyStrong),
          const SizedBox(height: 4),
          const Text(
            'Link a Google account to get your profile back on a new phone.',
            style: AppText.caption,
          ),
          const SizedBox(height: 14),
          SecondaryButton(
            label: 'Save my progress',
            onPressed: onTap,
            maxWidth: double.infinity,
          ),
        ],
      ),
    );
  }
}

/// The first item that matches, or null (also null for a null list).
T? _firstWhere<T>(Iterable<T>? items, bool Function(T) test) {
  if (items == null) return null;
  for (final item in items) {
    if (test(item)) return item;
  }
  return null;
}

/// Top-bar pill: 🔥 and the streak.
class _StatPill extends StatelessWidget {
  final String emoji;
  final String value;
  const _StatPill({required this.emoji, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: AppColors.borderStrong, width: 3),
        boxShadow: AppShadows.chunky,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 14)),
          const SizedBox(width: 6),
          Text(
            value,
            style: AppText.label.copyWith(color: AppColors.warning),
          ),
        ],
      ),
    );
  }
}

/// Frame 04's goal card, as "Goal N": matches finished out of the target.
/// Tap to change the target.
class _GoalCard extends StatelessWidget {
  final StudyProgress progress;
  final VoidCallback onTap;
  const _GoalCard({required this.progress, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fraction = progress.goalTarget == 0
        ? 0.0
        : (progress.goalDone / progress.goalTarget).clamp(0.0, 1.0);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.borderStrong, width: 3),
          boxShadow: AppShadows.chunky,
        ),
        child: Column(
          children: [
            Row(
              children: [
                const Text('🎯', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Goal ${progress.goalNumber}',
                    style: AppText.bodyStrong,
                  ),
                ),
                Text(
                  '${progress.goalDone} / ${progress.goalTarget} matches',
                  style: AppText.label.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              height: 14,
              decoration: BoxDecoration(
                color: AppColors.canvasAlt,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderStrong, width: 2),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: fraction),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) => FractionallySizedBox(
                      widthFactor: value,
                      heightFactor: 1,
                      child: const ColoredBox(color: AppColors.grass),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Frame 04's "Continue studying" card: the last topic or notes set.
class _ContinueCard extends StatelessWidget {
  final LastStudied last;
  final String? iconKey;
  final VoidCallback onTap;
  final bool flat; // inside an OpenContainer: no shadow of its own
  const _ContinueCard({
    required this.last,
    required this.iconKey,
    required this.onTap,
    this.flat = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
        decoration: BoxDecoration(
          color: AppColors.grapeSoft,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.borderStrong, width: 2),
          boxShadow: flat ? null : AppShadows.chunky,
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: last.isNotes || iconKey == null || iconKey!.isEmpty
                  ? const Text('📝', style: TextStyle(fontSize: 22))
                  : SubjectStyle.icon(iconKey!, size: 32),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Continue studying',
                    style: AppText.caption.copyWith(color: AppColors.grape),
                  ),
                  Text(
                    last.isNotes ? '${last.name} notes' : last.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.bodyStrong,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.play_arrow_rounded,
              size: 26,
              color: AppColors.grape,
            ),
          ],
        ),
      ),
    );
  }
}
