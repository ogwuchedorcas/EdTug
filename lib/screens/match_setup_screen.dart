import 'package:edtug/core/models/ai_profile.dart';
import 'package:edtug/core/models/match_mode.dart';
import 'package:edtug/core/models/question.dart';
import 'package:edtug/providers/profile_providers.dart';
import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_layout.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/theme/subject_style.dart';
import 'package:edtug/widgets/app_chip.dart';
import 'package:edtug/widgets/avatar.dart';
import 'package:edtug/widgets/match_length_slider.dart';
import 'package:edtug/widgets/primary_button.dart';
import 'package:edtug/widgets/round_back_button.dart';
import 'package:edtug/core/models/study_progress.dart';
import 'package:edtug/providers/progress_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';

import '../core/models/match_config.dart';
import '../core/models/subject.dart';
import '../core/models/topic.dart';
import '../providers/match_provider.dart';
import 'match_screen.dart';

/// Frames 06 (Local tug setup) and 07 (vs Tugsy setup, "versus" style).
///
/// The frames' Subject / Questions / Time-limit choices don't exist in the
/// game: the topic is already chosen and a match has a LENGTH, not a
/// question count. So "Subject" shows the chosen topic and the length
/// pickers choose 0:30 to 10:00.
class MatchSetupScreen extends ConsumerStatefulWidget {
  final Subject subject;
  final Topic topic;
  final MatchMode mode;
  final List<Question>? questions; // an AI set from the player's notes

  const MatchSetupScreen({
    super.key,
    required this.subject,
    required this.topic,
    required this.mode,
    this.questions,
  });

  @override
  ConsumerState<MatchSetupScreen> createState() => _MatchSetupScreenState();
}

class _MatchSetupScreenState extends ConsumerState<MatchSetupScreen> {
  /// The three AI personalities, in the order the ‹ › arrows go through.
  static const profiles = [
    AiProfile.speedster,
    AiProfile.challenger,
    AiProfile.professor,
  ];

  final _nameController = TextEditingController();
  Duration _length = const Duration(minutes: 2);
  int? _p1AvatarIndex; // null = the profile's avatar
  int _p2AvatarIndex = 1; // frog, as in frame 06
  int _profileIndex = 0;
  bool _starting = false; // blocks double taps while questions load

  bool get _isAi => widget.mode == MatchMode.ai;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  /// The signed-in player's name and avatar (index into AvatarPicker).
  /// [listen] is true only from build (ref.watch belongs in build; button
  /// handlers use ref.read).
  (String, int) _me({bool listen = false}) {
    final async = listen ? ref.watch(profileProvider) : ref.read(profileProvider);
    final me = async.when(
      data: (p) => p,
      loading: () => null,
      error: (_, _) => null,
    );
    final name = me?.nickname ?? 'You';
    final profileIndex = me == null
        ? 0
        : AvatarPicker.options.indexWhere((o) => o.id == me.avatarId);
    return (name, _p1AvatarIndex ?? (profileIndex < 0 ? 0 : profileIndex));
  }

  Future<void> _start() async {
    // Local tug needs landscape; vs Tugsy works either way round.
    if (!_isAi && AppLayout.tooNarrowForMatch(context)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Rotate your device to landscape to play.'),
        ),
      );
      return;
    }
    setState(() => _starting = true);

    final (myName, myAvatar) = _me();
    final typedName = _nameController.text.trim();

    try {
      // Home's "Continue studying" card offers this topic or notes set next.
      ref
          .read(progressProvider.notifier)
          .matchStarted(
            LastStudied(
              subjectId: widget.subject.id,
              topicId: widget.topic.id,
              name: widget.topic.name,
              isNotes: widget.questions != null,
            ),
          );
      await ref
          .read(matchProvider.notifier)
          .startMatch(
            MatchConfig(
              topicId: widget.topic.id,
              questions: widget.questions,
              playerOneName: myName,
              playerOneAvatar: AvatarPicker.options[myAvatar].emoji,
              duration: _length,
              opponent: _isAi ? profiles[_profileIndex] : null,
              playerTwoName: _isAi
                  ? 'Tugsy'
                  : (typedName.isEmpty ? 'Player 2' : typedName),
              playerTwoAvatar: _isAi
                  ? '🐘'
                  : AvatarPicker.options[_p2AvatarIndex].emoji,
            ),
          );
    } catch (e) {
      if (!mounted) return;
      setState(() => _starting = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not start: $e')));
      return;
    }

    if (!mounted) return;
    setState(() => _starting = false);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MatchScreen()),
    );
  }

  /// Bottom sheet with the avatar picker; returns the chosen index.
  Future<void> _pickAvatar({required bool playerOne}) async {
    final current = playerOne ? _me().$2 : _p2AvatarIndex;
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: AppColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Choose an avatar', style: AppText.subheading),
              const SizedBox(height: 16),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 325),
                child: AvatarPicker(
                  selectedIndex: current,
                  onChanged: (i) => Navigator.pop(context, i),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (playerOne) {
        _p1AvatarIndex = picked;
      } else {
        _p2AvatarIndex = picked;
      }
    });
  }

  @override
  Widget build(BuildContext context) =>
      _isAi ? _buildTugsy(context) : _buildLocal(context);

  // ── 06 Local tug setup ──────────────────────────────────────────────
  Widget _buildLocal(BuildContext context) {
    final (myName, myAvatar) = _me(listen: true);
    final maxWidth = AppLayout.menuMaxWidth(context);

    return Scaffold(
      body: AppBackground(
        backdrop: AppBackdrop.decor,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    // Berry header band
                    HeaderBand(
                      color: AppColors.berry,
                      radius: 36,
                      child: SafeArea(
                        bottom: false,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(maxWidth: maxWidth),
                            child: const Padding(
                              padding: EdgeInsets.fromLTRB(24, 20, 24, 22),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  RoundBackButton(),
                                  SizedBox(height: 20),
                                  Text('Local tug', style: AppText.title),
                                  SizedBox(height: 6),
                                  Text(
                                    'Both players answer at once — you\'ll '
                                    'hold the phone sideways.',
                                    style: AppText.body,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: maxWidth),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                  // Both cards hold the same pieces, so
                                  // they come out the same height.
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: _PlayerCard(
                                        tag: 'Player 1',
                                        color: AppColors.playerOne,
                                        softColor: AppColors.playerOneSoft,
                                        emoji: AvatarPicker
                                            .options[myAvatar]
                                            .emoji,
                                        name: Text(
                                          myName,
                                          textAlign: TextAlign.center,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppText.bodyStrong,
                                        ),
                                        onChangeAvatar: () =>
                                            _pickAvatar(playerOne: true),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _PlayerCard(
                                        tag: 'Player 2',
                                        color: AppColors.playerTwo,
                                        softColor: AppColors.playerTwoSoft,
                                        emoji: AvatarPicker
                                            .options[_p2AvatarIndex]
                                            .emoji,
                                        name: TextField(
                                          controller: _nameController,
                                          maxLength: 12,
                                          textAlign: TextAlign.center,
                                          textCapitalization:
                                              TextCapitalization.words,
                                          style: AppText.bodyStrong,
                                          cursorColor: AppColors.brandPrimary,
                                          decoration: InputDecoration(
                                            isCollapsed: true,
                                            border: InputBorder.none,
                                            counterText: '',
                                            hintText: 'Add name',
                                            hintStyle: AppText.bodyStrong
                                                .copyWith(
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                          ),
                                        ),
                                        onChangeAvatar: () =>
                                            _pickAvatar(playerOne: false),
                                      ),
                                    ),
                                  ],
                              ),
                              const SizedBox(height: 20),
                              const Text('Topic', style: AppText.label),
                              const SizedBox(height: 10),
                              AppChip(label: widget.topic.name, selected: true),
                              const SizedBox(height: 16),
                              MatchLengthSlider(
                                value: _length,
                                onChanged: (d) => setState(() => _length = d),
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
            SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                    child: PrimaryButton(
                      label: _starting ? 'Loading...' : 'Start the tug',
                      onPressed: _starting ? null : _start,
                      maxWidth: double.infinity,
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

  // ── 07 vs Tugsy setup ("versus") ────────────────────────────────────
  Widget _buildTugsy(BuildContext context) {
    final (myName, myAvatar) = _me(listen: true);
    final profile = profiles[_profileIndex];
    final maxWidth = AppLayout.menuMaxWidth(context);

    Widget centered(Widget child) => Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: AppBackground(
        backdrop: AppBackdrop.decor,
        child: SingleChildScrollView(
        child: Column(
          children: [
            // You panel (red)
            HeaderBand(
              color: AppColors.playerOne,
              radius: 0,
              child: SafeArea(
                bottom: false,
                child: centered(
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 56),
                    child: Column(
                      children: [
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: RoundBackButton(),
                        ),
                        Container(
                          width: 96,
                          height: 96,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: AppColors.playerOneSoft,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            AvatarPicker.options[myAvatar].emoji,
                            style: const TextStyle(fontSize: 48),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$myName (You)',
                          style: AppText.headingInverse,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Tugsy panel (sky). The VS badge sits on its top edge,
            // half over the red panel; it's drawn here so it paints on top.
            HeaderBand(
              color: AppColors.sky,
              radius: 0,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.topCenter,
                children: [
                  centered(
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 36, 24, 20),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _ArrowButton(
                                icon: Icons.chevron_left_rounded,
                                onTap: () => setState(
                                  () => _profileIndex =
                                      (_profileIndex - 1 + profiles.length) %
                                      profiles.length,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Container(
                                width: 96,
                                height: 96,
                                alignment: Alignment.center,
                                decoration: const BoxDecoration(
                                  color: AppColors.sunSoft,
                                  shape: BoxShape.circle,
                                ),
                                child: SvgPicture.asset(
                                  'assets/images/tugsy.svg',
                                  width: 76,
                                  height: 68.4,
                                ),
                              ),
                              const SizedBox(width: 16),
                              _ArrowButton(
                                icon: Icons.chevron_right_rounded,
                                onTap: () => setState(
                                  () => _profileIndex =
                                      (_profileIndex + 1) % profiles.length,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '${profile.name} Tugsy',
                            style: AppText.headingInverse,
                          ),
                          const SizedBox(height: 10),
                          _Pill(profile.description),
                          const SizedBox(height: 14),
                          _Meter(label: 'Speed', value: _speedOf(profile)),
                          const SizedBox(height: 6),
                          _Meter(
                            label: 'Accuracy',
                            value: _accuracyOf(profile),
                          ),
                          const SizedBox(height: 12),
                          _Dots(count: profiles.length, index: _profileIndex),
                        ],
                      ),
                    ),
                  ),
                  const Positioned(
                    top: -_VsBadge.height / 2,
                    child: _VsBadge(),
                  ),
                ],
              ),
            ),
            // Settings sheet
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: AppColors.canvas,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              transform: Matrix4.translationValues(0, -20, 0),
              child: SafeArea(
                top: false,
                child: centered(
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Topic', style: AppText.subheading),
                        const SizedBox(height: 10),
                        _TopicCard(
                          name: widget.topic.name,
                          color: SubjectStyle.colorFor(widget.subject),
                        ),
                        const SizedBox(height: 14),
                        MatchLengthSlider(
                          title: 'How long?',
                          titleStyle: AppText.subheading,
                          value: _length,
                          onChanged: (d) => setState(() => _length = d),
                        ),
                        const SizedBox(height: 20),
                        _BigStartButton(
                          busy: _starting,
                          onTap: _starting ? null : _start,
                        ),
                      ],
                    ),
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

  /// Speed meter from the AI's answer delay: ~1 s = full, ~5 s = empty.
  static double _speedOf(AiProfile p) {
    var total = 0.0;
    for (final m in p.moods) {
      total += (m.minDelay.inMilliseconds + m.maxDelay.inMilliseconds) / 2;
    }
    final avg = total / p.moods.length;
    return ((5000 - avg) / 4000).clamp(0.1, 1.0);
  }

  /// Accuracy meter: the average chance of answering correctly.
  static double _accuracyOf(AiProfile p) {
    var total = 0.0;
    for (final m in p.moods) {
      total += m.accuracy;
    }
    return (total / p.moods.length).clamp(0.0, 1.0);
  }
}

// ── Pieces used above ─────────────────────────────────────────────────

class _PlayerCard extends StatelessWidget {
  final String tag;
  final Color color;
  final Color softColor;
  final String emoji;
  final Widget name;
  final VoidCallback onChangeAvatar;

  const _PlayerCard({
    required this.tag,
    required this.color,
    required this.softColor,
    required this.emoji,
    required this.name,
    required this.onChangeAvatar,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: color, width: 3),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
            child: Text(tag, style: AppText.captionInverse),
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: onChangeAvatar,
            child: Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: softColor, shape: BoxShape.circle),
              child: Text(emoji, style: const TextStyle(fontSize: 32)),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            height: 44,
            width: double.infinity,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: AppColors.borderSubtle, width: 2),
            ),
            child: name,
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: onChangeAvatar,
            child: Text(
              'Change avatar',
              style: AppText.caption.copyWith(color: AppColors.brandPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

class _ArrowButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _ArrowButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.surface,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.borderStrong, width: 2),
        boxShadow: AppShadows.chunky,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Icon(icon, color: AppColors.textPrimary, size: 26),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  const _Pill(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      decoration: BoxDecoration(
        color: AppColors.sun,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: AppColors.borderStrong, width: 2),
        boxShadow: AppShadows.chunky,
      ),
      child: Text(text, style: AppText.label),
    );
  }
}

/// Label + a rounded bar filled to [value] (0 to 1).
class _Meter extends StatelessWidget {
  final String label;
  final double value;
  const _Meter({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 70,
          child: Text(label, style: AppText.labelInverse),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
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
                child: FractionallySizedBox(
                  widthFactor: value,
                  heightFactor: 1,
                  child: const ColoredBox(color: AppColors.sun),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Dots extends StatelessWidget {
  final int count;
  final int index;
  const _Dots({required this.count, required this.index});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              color: i == index ? AppColors.sun : AppColors.surface,
              shape: BoxShape.circle,
            ),
          ),
      ],
    );
  }
}

/// The VS badge: a wide, flatter pill (shorter than it is wide).
class _VsBadge extends StatelessWidget {
  const _VsBadge();

  static const double width = 76;
  static const double height = 52;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.sun,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: AppColors.borderStrong, width: 4),
        boxShadow: AppShadows.chunky,
      ),
      child: const Text('VS', style: AppText.title),
    );
  }
}

/// The chosen topic, as the selected card in the subject's colour.
class _TopicCard extends StatelessWidget {
  final String name;
  final Color color;
  const _TopicCard({required this.name, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderStrong, width: 3),
        boxShadow: AppShadows.chunky,
      ),
      child: Text(
        name,
        textAlign: TextAlign.center,
        style: AppText.labelInverse,
      ),
    );
  }
}

/// v3 "Big button/Start the tug": 64 px tall with a lightning bolt.
class _BigStartButton extends StatelessWidget {
  final bool busy;
  final VoidCallback? onTap;
  const _BigStartButton({required this.busy, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.6 : 1,
      child: Container(
        height: 64,
        margin: const EdgeInsets.only(bottom: 4),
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
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('⚡', style: TextStyle(fontSize: 24)),
                const SizedBox(width: 10),
                Text(
                  busy ? 'Loading...' : 'Start the tug',
                  style: AppText.heading,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
