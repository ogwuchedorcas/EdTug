import 'question.dart';

enum Player { one, two }
/// countdown: the 3-2-1-Go before play (frame 22). The clock is stopped
/// and answers are ignored until it ends.
enum MatchStatus { countdown, playing, finished }

/// One player's score and the question currently on their screen.
class PlayerProgress {
  final int score;
  final Question currentQuestion;
  final int answered; // questions answered so far, right or wrong
  final int streak; // correct answers in a row, right now
  final int bestStreak; // the longest streak this match

  const PlayerProgress({
    required this.currentQuestion,
    this.score = 0,
    this.answered = 0,
    this.streak = 0,
    this.bestStreak = 0,
  });

  PlayerProgress copyWith({
    int? score,
    Question? currentQuestion,
    int? answered,
    int? streak,
    int? bestStreak,
  }) {
    return PlayerProgress(
      score: score ?? this.score,
      currentQuestion: currentQuestion ?? this.currentQuestion,
      answered: answered ?? this.answered,
      streak: streak ?? this.streak,
      bestStreak: bestStreak ?? this.bestStreak,
    );
  }
}

/// A snapshot of the whole match at one moment.
class MatchState {
  final PlayerProgress playerOne;
  final PlayerProgress playerTwo;
  final Duration remaining;
  final MatchStatus status;

  /// While counting down: 3, 2, 1, then 0 for "Go!".
  final int countdown;

  const MatchState({
    required this.playerOne,
    required this.playerTwo,
    required this.remaining,
    this.status = MatchStatus.playing,
    this.countdown = 0,
  });

  MatchState copyWith({
    PlayerProgress? playerOne,
    PlayerProgress? playerTwo,
    Duration? remaining,
    MatchStatus? status,
    int? countdown,
  }) {
    return MatchState(
      playerOne: playerOne ?? this.playerOne,
      playerTwo: playerTwo ?? this.playerTwo,
      remaining: remaining ?? this.remaining,
      status: status ?? this.status,
      countdown: countdown ?? this.countdown,
    );
  }

  PlayerProgress progressOf(Player player) =>
      player == Player.one ? playerOne : playerTwo;

  bool get isFinished => status == MatchStatus.finished;
  bool get isCountingDown => status == MatchStatus.countdown;
  bool get isPlaying => status == MatchStatus.playing;

  /// Positive = rope toward player one, negative = toward player two.
  int get ropePosition => playerOne.score - playerTwo.score;

  /// Null means a tie, or the match isn't finished (check [isFinished] first).
  Player? get winner {
    if (!isFinished || ropePosition == 0) return null;
    return ropePosition > 0 ? Player.one : Player.two;
  }
}
