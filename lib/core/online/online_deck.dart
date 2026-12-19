import 'dart:math';

import '../engine/question_deck.dart';
import '../models/question.dart';
import 'online_constants.dart';

/// How many turns a player could ever use: the 600 ms rule caps their speed.
int turnsFor(Duration duration) =>
    duration.inMilliseconds ~/ minAnswerGapMs + 5;

/// One player's questions for one round, in order. Index 0 is turn 1.
class OnlineDeck {
  final List<Question> questions;
  const OnlineDeck(this.questions);

  factory OnlineDeck.build(
    List<Question> pool,
    Duration duration, {
    Random? random,
  }) {
    final deck = QuestionDeck(pool, random: random);
    return OnlineDeck(List.generate(turnsFor(duration), (_) => deck.next()));
  }

  Question forTurn(int turn) => questions[turn - 1];

  /// What the phone commits to decks/{room}/{round}/{uid}: {"1": "q7", ...}
  Map<String, String> toEntries() => {
    for (var i = 0; i < questions.length; i++) '${i + 1}': questions[i].id,
  };
}