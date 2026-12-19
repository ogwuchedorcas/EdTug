import 'question.dart';

/// One AI-generated set the player owns (one document under users/{uid}/sets).
class QuizSet {
  final String id;
  final String name;      // e.g. "Complementary Sets"
  final String subject;   // subject id, e.g. "math"
  final List<Question> questions;
  final DateTime createdAt;

  const QuizSet({
    required this.id,
    required this.name,
    required this.subject,
    required this.questions,
    required this.createdAt,
  });

  /// Always computed from the list, so it can never disagree with it.
  int get questionCount => questions.length;
}

/// What generating a set returns: where it is and what happened.
class GenerateResult {
  final String setId;
  final int questionCount;
  final int dropped; // questions the server rejected as bad

  const GenerateResult({
    required this.setId,
    required this.questionCount,
    required this.dropped,
  });
}