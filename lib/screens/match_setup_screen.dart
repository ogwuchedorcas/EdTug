import 'package:edtug/core/models/ai_profile.dart';
import 'package:edtug/core/models/match_mode.dart';
import 'package:edtug/core/models/question.dart';
import 'package:edtug/providers/profile_providers.dart';
import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_layout.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/avatar.dart';
import 'package:edtug/widgets/game_length_slider.dart';
import 'package:edtug/widgets/primary_button.dart';
import 'package:edtug/widgets/screen_frame.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/match_config.dart';
import '../core/models/subject.dart';
import '../core/models/topic.dart';
import '../providers/match_provider.dart';
import 'match_screen.dart';

class MatchSetupScreen extends ConsumerStatefulWidget {
  final Subject subject;
  final Topic topic;
  final MatchMode mode;

    final List<Question>? questions;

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
  static const profiles = [
    AiProfile.challenger,
    AiProfile.speedster,
    AiProfile.professor,
  ];

  /// Placeholder art until the character PNGs are exported.
  static const _profileEmoji = {
    AiProfile.challenger: '🤓',
    AiProfile.speedster: '😄',
    AiProfile.professor: '🧑‍🔬',
  };

  final _nameController = TextEditingController();
  int _lengthIndex = 2; // starts on 2:00
  int _avatarIndex = 2;
  AiProfile _profile = AiProfile.speedster;
  bool _starting = false; // blocks double taps while questions load
  bool get _isAi => widget.mode == MatchMode.ai;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (AppLayout.tooNarrowForMatch(context)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Rotate your device to landscape to play.'),
        ),
      );
      return;
    }
    setState(() => _starting = true);

    final typedName = _nameController.text.trim();
    final me = ref
        .read(profileProvider)
        .when(data: (p) => p, loading: () => null, error: (_, __) => null);

    try {
      await ref
          .read(matchProvider.notifier)
          .startMatch(
            MatchConfig(
              topicId: widget.topic.id,
              questions: widget.questions,
              playerOneName: me?.nickname ?? 'You',
              playerOneAvatar: me == null
                  ? '🦊'
                  : AvatarPicker.byId(me.avatarId).emoji,
              duration: GameLengthSlider.options[_lengthIndex],
              opponent: _isAi ? _profile : null,
              playerTwoName: _isAi
                  ? 'Tugsy'
                  : (typedName.isEmpty ? 'Player 2' : typedName),
              playerTwoAvatar: _isAi
                  ? '🤖'
                  : AvatarPicker.options[_avatarIndex].emoji,
            ),
          );
    } catch (e) {
      if (!mounted) return;
      setState(() => _starting = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not start: $e')));
      return;
    }

    if (!mounted) return;
    setState(() => _starting = false);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MatchScreen()),
    );
  }

  Widget _localSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _ModeSummary(
          emoji: '🦁',
          color: Color(0xFFFFF4B8),
          size: 55,
          title: 'Local tug',
          subtitle: 'Pass the device and take turns',
        ),
        const SizedBox(height: 32),
        const Text('Player 2 name', style: AppText.label),
        const SizedBox(height: 11),
        TextField(
          controller: _nameController,
          maxLength: 12,
          textCapitalization: TextCapitalization.words,
          style: AppText.input,
          decoration: InputDecoration(
            hintText: 'Player 2',
            hintStyle: AppText.input.copyWith(color: AppColors.placeholder),
            counterText: '', // hides the "0/12" counter
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 21,
              vertical: 16,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 32),
        const Text('Select avatar', style: AppText.label),
        const SizedBox(height: 12),
        AvatarPicker(
          selectedIndex: _avatarIndex,
          onChanged: (i) => setState(() => _avatarIndex = i),
        ),
      ],
    );
  }

  Widget _aiSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _ModeSummary(
          emoji: '🤖',
          color: Color(0xFFD8F0E4),
          size: 85,
          title: 'Tug vs AI',
          subtitle: 'Practice against Tugsy, solo',
        ),
        const SizedBox(height: 30),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < profiles.length; i++) ...[
                if (i > 0) const SizedBox(width: 15),
                Expanded(
                  child: _ProfileCard(
                    emoji: _profileEmoji[profiles[i]] ?? '🤖',
                    profile: profiles[i],
                    selected: profiles[i] == _profile,
                    onTap: () => setState(() => _profile = profiles[i]),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ScreenFrame(
        backdrop: AppBackdrop.decor,
        showBackButton: true,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 40),
                    Text(
                      _isAi ? 'AI Tug Room' : 'Local tug room',
                      style: AppText.heading,
                    ),
                    const SizedBox(height: 24),
                    if (_isAi) _aiSection() else _localSection(),
                    const SizedBox(height: 32),
                    GameLengthSlider(
                      index: _lengthIndex,
                      onChanged: (i) => setState(() => _lengthIndex = i),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
            PrimaryButton(
              label: _starting ? 'Loading...' : 'Start the tug',
              onPressed: _starting ? null : _start,
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

class _ModeSummary extends StatelessWidget {
  final String emoji;
  final Color color;
  final double size;
  final String title;
  final String subtitle;

  const _ModeSummary({
    required this.emoji,
    required this.color,
    required this.size,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: Text(emoji, style: TextStyle(fontSize: size * 0.47)),
        ),
        const SizedBox(width: 29),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppText.title),
              const SizedBox(height: 5),
              Text(subtitle, style: AppText.body),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfileCard extends StatelessWidget {
  final String emoji;
  final AiProfile profile;
  final bool selected;
  final VoidCallback onTap;

  const _ProfileCard({
    required this.emoji,
    required this.profile,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.ink,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 110),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: selected ? AppColors.orange : Colors.transparent,
              width: 3,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 34)),
              const SizedBox(height: 6),
              Text(
                profile.name,
                textAlign: TextAlign.center,
                style: AppText.cardName,
              ),
              const SizedBox(height: 3),
              Text(
                profile.description,
                textAlign: TextAlign.center,
                style: AppText.cardCaption,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
