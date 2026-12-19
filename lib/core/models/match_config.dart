import 'package:edtug/core/models/ai_profile.dart';
import 'package:edtug/core/models/question.dart';

class MatchConfig {
  static const minDuration = Duration(seconds: 30);
  static const maxDuration = Duration(minutes: 10);

  final String playerOneName;
  final String playerOneAvatar;

  final String playerTwoName;
  final String playerTwoAvatar;

  final String topicId;
  final Duration duration;

  final AiProfile? opponent;
   /// Ready-made questions to play, e.g. a player's own AI-made set.
  /// When null, the match loads the topic's questions from the repository.
  final List<Question>? questions;

  MatchConfig({
    required this.topicId,
    required this.duration,
    this.opponent,
    this.questions,
    this.playerOneName = 'You',
    this.playerOneAvatar = '🦊',
    this.playerTwoName = 'Player 2',
    this.playerTwoAvatar = '🐸',
  }) : assert(
         duration >= minDuration && duration <= maxDuration,
         'Duration must be between 0:30 and 10:00',
       );
}
