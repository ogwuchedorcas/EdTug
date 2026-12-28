import 'package:edtug/widgets/avatar.dart';
import 'package:edtug/widgets/result_layout.dart';
import 'package:edtug/widgets/tugsy_rive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';

import '../core/models/match_state.dart';
import '../providers/match_provider.dart';
import '../providers/progress_provider.dart';
import '../theme/app_text.dart';
import '../theme/app_colors.dart';

/// Frames 27-29 (won / lost / draw) for local and vs Tugsy matches.
/// "Review N missed questions" and "Avg. time" from the frames aren't built
/// (the game doesn't record either yet); the third stat is "Answered".
class GameOverScreen extends ConsumerWidget {
  final MatchState match;
  const GameOverScreen({super.key, required this.match});

  /// "Goal 2 complete!" when this match finished a goal.
  static Widget? _goalNote(WidgetRef ref) {
    final done = ref.read(progressProvider.notifier).justCompletedGoal;
    if (done == null) return null;
    final next = ref.watch(progressProvider).goalTarget;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.successSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.success, width: 2),
      ),
      child: Text(
        '🎯 Goal $done complete! Next goal: $next matches.',
        textAlign: TextAlign.center,
        style: AppText.label.copyWith(color: AppColors.success),
      ),
    );
  }

  void _goHome(BuildContext context, WidgetRef ref) {
    // Leave first, then forget the match, so nothing flashes in between.
    Navigator.of(context).popUntil((route) => route.isFirst);
    ref.read(matchProvider.notifier).clearMatch();
  }

  /// Whose stats a local match shows: the winner, or on a draw the better
  /// accuracy (still level = Player 1).
  static Player _featured(MatchState match, Player? winner) {
    if (winner != null) return winner;
    double acc(PlayerProgress p) =>
        p.answered == 0 ? 0 : p.score / p.answered;
    return acc(match.playerTwo) > acc(match.playerOne)
        ? Player.two
        : Player.one;
  }

  /// Accuracy, best combo and questions answered for one player.
  static List<ResultStat> _stats(PlayerProgress p) {
    final accuracy = p.answered == 0
        ? 0
        : (p.score * 100 / p.answered).round();
    return [
      ('$accuracy%', 'Accuracy'),
      ('×${p.bestStreak}', 'Best combo'),
      ('${p.answered}', 'Answered'),
    ];
  }

  /// Tugsy's pose for the result: lost / draw, or for a win the trophy
  /// when the winner answered 80% or more correctly, else the victory jump.
  static TugsyPose _pose(ResultKind kind, PlayerProgress? winner) {
    switch (kind) {
      case ResultKind.lost:
        return TugsyPose.gameLost;
      case ResultKind.draw:
        return TugsyPose.gameDraw;
      case ResultKind.won:
        final w = winner;
        final accuracy = (w == null || w.answered == 0)
            ? 0.0
            : w.score / w.answered;
        return accuracy >= 0.8 ? TugsyPose.gameWon2 : TugsyPose.gameWon1;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(matchProvider.notifier);
    final config = notifier.config;
    final vsAi = notifier.isVsAi;

    final nameOne = config?.playerOneName ?? 'You';
    final nameTwo = vsAi ? 'Tugsy' : (config?.playerTwoName ?? 'Player 2');
    final avatarOne = config?.playerOneAvatar ?? '🦊';
    final avatarTwo = config?.playerTwoAvatar ?? '🐸';
    final winner = match.winner;

    // Won / lost / draw, always from player one's side against Tugsy; in a
    // local match someone always "won" unless it's a draw.
    final kind = winner == null
        ? ResultKind.draw
        : (vsAi && winner == Player.two)
        ? ResultKind.lost
        : ResultKind.won;

    final winnerName = winner == Player.one ? nameOne : nameTwo;
    final winnerStreak = winner == Player.two
        ? match.playerTwo.bestStreak
        : match.playerOne.bestStreak;

    final (String title, String subtitle) = switch (kind) {
      ResultKind.won when vsAi => (
        'You won the tug!',
        winnerStreak >= 2
            ? 'Great pulling, $nameOne — best streak ×$winnerStreak!'
            : 'Great pulling, $nameOne!',
      ),
      ResultKind.won => (
        '$winnerName won the tug!',
        winnerStreak >= 2
            ? 'Great pulling, $winnerName — best streak ×$winnerStreak!'
            : 'Great pulling, $winnerName!',
      ),
      ResultKind.lost => (
        'Tugsy won this time',
        'So close! Tug again and pull back harder.',
      ),
      ResultKind.draw => (
        'It\'s a draw!',
        'Perfectly balanced. Rematch to break the tie?',
      ),
    };

    final left = ResultSide(
      avatar: Text(avatarOne, style: const TextStyle(fontSize: 48)),
      avatarColor: AppColors.accentSoft,
      name: vsAi ? 'You' : nameOne,
      score: match.playerOne.score,
    );
    final right = ResultSide(
      avatar: vsAi
          ? SvgPicture.asset('assets/images/tugsy.svg', width: 76, height: 68.4)
          : Text(avatarTwo, style: const TextStyle(fontSize: 48)),
      avatarColor: vsAi
          ? AppColors.playerTwoSoft
          : AvatarPicker.colorFor(avatarTwo),
      name: nameTwo,
      score: match.playerTwo.score,
    );

    return PopScope(
      // The system back button does the same as "Back to home".
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _goHome(context, ref);
      },
      child: ResultLayout(
        kind: kind,
        title: title,
        subtitle: subtitle,
        left: left,
        right: right,
        leftWon: winner == null ? null : winner == Player.one,
        // vs Tugsy: your stats. Local: only the winner's (on a draw, the
        // player with the better accuracy), headed with their name.
        statCards: vsAi
            ? [(null, _stats(match.playerOne))]
            : [
                _featured(match, winner) == Player.one
                    ? (nameOne, _stats(match.playerOne))
                    : (nameTwo, _stats(match.playerTwo)),
              ],
        hero: TugsyRive(
          pose: _pose(
            kind,
            winner == null
                ? null
                : (winner == Player.one ? match.playerOne : match.playerTwo),
          ),
          width: 248,
          height: 210,
        ),
        note: _goalNote(ref),
        primaryLabel: 'Tug again',
        onPrimary: () => ref.read(matchProvider.notifier).rematch(),
        onHome: () => _goHome(context, ref),
      ),
    );
  }
}
