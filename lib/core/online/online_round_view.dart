import 'dart:math' show max;

import '../models/match_state.dart' show Player;
import 'online_constants.dart';

/// Everything the screen needs, worked out from database facts.
/// Times are server-corrected milliseconds. Scores are counts of point cards.
class OnlineRoundView {
  final int durationMs;
  final int startAtMs;
  final int? endedAtMs; // set when the round was ended early (the whistle)
  final int playerOnePoints;
  final int playerTwoPoints;

  const OnlineRoundView({
    required this.durationMs,
    required this.startAtMs,
    this.endedAtMs,
    required this.playerOnePoints,
    required this.playerTwoPoints,
  });

  int get endAtMs => startAtMs + durationMs;
  bool get endedEarly => endedAtMs != null;

  /// Can the players still answer?
  bool isPlaying(int nowMs) => !endedEarly && nowMs < endAtMs;

  Duration remaining(int nowMs) => endedEarly
      ? Duration.zero
      : Duration(milliseconds: max(0, endAtMs - nowMs));

  /// Can any more points still arrive? Claims are accepted a few seconds late.
  bool isFinal(int nowMs) => endedEarly || nowMs >= endAtMs + claimGraceMs;

  /// Positive = rope toward player one.
  int get ropePosition => playerOnePoints - playerTwoPoints;

  /// Null = a tie, or the scores can still change (check isFinal first).
  Player? winner(int nowMs) {
    if (!isFinal(nowMs) || ropePosition == 0) return null;
    return ropePosition > 0 ? Player.one : Player.two;
  }
}

/// When the whistle may be blown, given the opponent's presence value from the
/// database: true (online) or a number (the time their connection was lost).
/// Null means "not lost, no whistle".
int? whistleDueAtMs(Object? opponentPresence) =>
    opponentPresence is num ? opponentPresence.toInt() + whistleAfterMs : null;