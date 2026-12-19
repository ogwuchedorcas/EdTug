import 'dart:math';

import 'package:edtug/theme/app_background.dart';
import 'package:edtug/widgets/avatar.dart';
import 'package:edtug/widgets/sunburst_underlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/match_state.dart';
import '../providers/match_provider.dart';
import '../theme/app_text.dart';
import '../widgets/primary_button.dart';
import '../widgets/screen_frame.dart';
import '../widgets/secondary_button.dart';

class GameOverScreen extends ConsumerWidget {
  final MatchState match;
  const GameOverScreen({super.key, required this.match});

  void _goHome(BuildContext context, WidgetRef ref) {
    // Leave first, then forget the match, so nothing flashes in between.
    Navigator.of(context).popUntil((route) => route.isFirst);
    ref.read(matchProvider.notifier).clearMatch();
  }

  String _headline(Player? winner, String nameOne, String nameTwo) =>
      switch (winner) {
        Player.one => '$nameOne won the tug!',
        Player.two => '$nameTwo won the tug!',
        null => "It's a tie!",
      };

  String _subline(Player? winner, bool vsAi) {
    if (winner == null) return 'Evenly matched';
    if (winner == Player.two && vsAi) return 'Good try, go again!';
    return 'Great work';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(matchProvider.notifier);
    final config = notifier.config;
    final vsAi = notifier.isVsAi;

    final nameOne = config?.playerOneName ?? 'You';
    final nameTwo = config?.playerTwoName ?? 'Player 2';
    final avatarOne = config?.playerOneAvatar ?? '🦊';
    final avatarTwo = config?.playerTwoAvatar ?? '🐸';

    // Two humans: each player's stats sit under their own score.
    // Versus the AI: one centred block, as in the design.
    final statsUnderPlayers = !vsAi;
    // Rays only when someone is celebrating: any win in local play, or a
    // win for the human against the AI.
    final celebrate =
        match.winner != null && !(vsAi && match.winner == Player.two);
    final size = MediaQuery.sizeOf(context);
    final scale = min(max(size.width / 440, size.height / 956), 1.1);

    return PopScope(
      // The system back button does the same as "Back to home".
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _goHome(context, ref);
      },
      child: Scaffold(
        body: ScreenFrame(
          backdrop: AppBackdrop.result,
          underlay: celebrate
              ? SunburstUnderlay(
                  asset: 'assets/images/sunburst.svg',
                  centerY: 238 * scale,
                )
              : null,
          showBackButton: false,
          child: SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(height: 60),
                Text(
                  _headline(match.winner, nameOne, nameTwo),
                  textAlign: TextAlign.center,
                  style: AppText.title,
                ),
                const SizedBox(height: 10),
                Text(
                  _subline(match.winner, vsAi),
                  style: AppText.resultSubtitle,
                ),
                const SizedBox(height: 36),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _PlayerResult(
                        avatar: avatarOne,
                        name: nameOne,
                        score: match.playerOne.score,
                        stats: statsUnderPlayers ? match.playerOne : null,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(top: 38),
                      child: Text('vs', style: AppText.title),
                    ),
                    Expanded(
                      child: _PlayerResult(
                        avatar: avatarTwo,
                        name: nameTwo,
                        score: match.playerTwo.score,
                        stats: statsUnderPlayers ? match.playerTwo : null,
                      ),
                    ),
                  ],
                ),
                if (!statsUnderPlayers) ...[
                  const SizedBox(height: 44),
                  _StatsBlock(progress: match.playerOne),
                ],
                const SizedBox(height: 44),
                PrimaryButton(
                  label: 'Tug again',
                  height: 63,
                  maxWidth: 360,
                  onPressed: () => ref.read(matchProvider.notifier).rematch(),
                ),
                const SizedBox(height: 36),
                SecondaryButton(
                  label: 'Back to home',
                  height: 63,
                  maxWidth: 360,
                  onPressed: () => _goHome(context, ref),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayerResult extends StatelessWidget {
  final String avatar;
  final String name;
  final int score;
  final PlayerProgress? stats; // shown under the name when not null

  const _PlayerResult({
    required this.avatar,
    required this.name,
    required this.score,
    this.stats,
  });

  @override
  Widget build(BuildContext context) {
    final s = stats;

    return Column(
      children: [
        Container(
          width: 100,
          height: 100,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AvatarPicker.colorFor(avatar),
            shape: BoxShape.circle,
          ),
          child: Text(avatar, style: const TextStyle(fontSize: 40)),
        ),
        const SizedBox(height: 30),
        Text('$score', style: AppText.bigNumber),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.label,
        ),
        if (s != null) ...[
          const SizedBox(height: 28),
          _StatsBlock(progress: s, compact: true),
        ],
      ],
    );
  }
}

/// "11 / 14  answered correctly" plus the best streak.
/// [compact] is the smaller version used under each player in local matches.
class _StatsBlock extends StatelessWidget {
  final PlayerProgress progress;
  final bool compact;

  const _StatsBlock({required this.progress, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final big = compact
        ? AppText.statBig.copyWith(fontSize: 26)
        : AppText.statBig;
    final small = compact ? AppText.stat.copyWith(fontSize: 16) : AppText.stat;

    return Column(
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '${progress.score} /', style: big),
              TextSpan(text: ' ${progress.answered}', style: small),
            ],
          ),
        ),
        Text(
          compact ? 'answered correctly' : 'questions answered correctly',
          textAlign: TextAlign.center,
          style: small,
        ),
        if (progress.bestStreak >= 2) ...[
          SizedBox(height: compact ? 10 : 20),
          Text('×${progress.bestStreak} Combos', style: small),
        ],
      ],
    );
  }
}
