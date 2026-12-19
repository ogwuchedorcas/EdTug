import 'dart:math' show max;

import 'package:edtug/core/models/answer.dart';

import '../models/match_state.dart';
import '../models/question.dart';

class MatchEngine {
  static MatchState start({
    required Question firstForOne,
    required Question firstForTwo,
    required Duration duration,
  }) {
    return MatchState(
      playerOne: PlayerProgress(currentQuestion: firstForOne),
      playerTwo: PlayerProgress(currentQuestion: firstForTwo),
      remaining: duration,
    );
  }

  /// A player submits an answer and receives their next question.
  static MatchState answer(
    MatchState state,
    Player player,
    Answer submitted,
    Question nextQuestion,
  ) {
    if (state.isFinished) return state; // time's up, ignore taps

    final progress = state.progressOf(player);
    final correct = progress.currentQuestion.isCorrect(submitted);
    final streak = correct ? progress.streak + 1 : 0;

    final updated = progress.copyWith(
      score: correct
          ? progress.score + 1
          : progress.score, // wrong = no penalty
      answered: progress.answered + 1,
      streak: streak,
      bestStreak: max(streak, progress.bestStreak),
      currentQuestion: nextQuestion,
    );
    return player == Player.one
        ? state.copyWith(playerOne: updated)
        : state.copyWith(playerTwo: updated);
  }

  /// Time passes. When it runs out, the match is over.
  static MatchState tick(MatchState state, Duration elapsed) {
    if (state.isFinished) return state;

    final left = state.remaining - elapsed;
    if (left <= Duration.zero) {
      return state.copyWith(
        remaining: Duration.zero,
        status: MatchStatus.finished,
      );
    }
    return state.copyWith(remaining: left);
  }

  /// Finishes the match immediately, keeping the scores as they are.
  static MatchState end(MatchState state) {
    if (state.isFinished) return state;
    return state.copyWith(status: MatchStatus.finished);
  }
}
