import 'answer.dart';

/// Any question the game can ask. Exactly two kinds exist (sealed).
sealed class Question {
  final String id;
  final String subject;
  final String topic;
  final String questionText;
  final String? explanation;

  const Question({
    required this.id,
    required this.subject,
    required this.topic,
    required this.questionText,
    this.explanation,
  });

  /// Builds the right kind of question from one JSON object.
  /// A missing "type" means multiple choice.
  factory Question.fromJson(Map<String, dynamic> json) {
    final type = json['type'] as String? ?? 'mcq';
    return switch (type) {
      'mcq' => MultipleChoiceQuestion.fromJson(json),
      'typed' => TypedQuestion.fromJson(json),
      _ => throw FormatException(
          'Unsupported question type "$type" in question ${json['id']}',
        ),
    };
  }

  /// Is this answer correct? An answer of the wrong kind is never correct.
  bool isCorrect(Answer answer);

  /// The right answer as text (for the result screen).
  String get correctAnswer;
}

class MultipleChoiceQuestion extends Question {
  final List<String> options;
  final int correctIndex;

  MultipleChoiceQuestion({
    required super.id,
    required super.subject,
    required super.topic,
    required super.questionText,
    super.explanation,
    required this.options,
    required this.correctIndex,
  }) : assert(options.length >= 2, 'A question needs at least 2 options'),
       assert(
         correctIndex >= 0 && correctIndex < options.length,
         'correctIndex must point to one of the options',
       );

  factory MultipleChoiceQuestion.fromJson(Map<String, dynamic> json) {
    return MultipleChoiceQuestion(
      id: json['id'] as String,
      subject: json['subject'] as String,
      topic: json['topic'] as String,
      questionText: json['question'] as String,
      explanation: json['explanation'] as String?,
      options: List<String>.from(json['options'] as List),
      correctIndex: json['correctIndex'] as int,
    );
  }

  @override
  bool isCorrect(Answer answer) =>
      answer is ChoiceAnswer && answer.index == correctIndex;

  @override
  String get correctAnswer => options[correctIndex];
}

/// How a typed question is entered: number pad or keyboard.
enum InputMode { number, text }

class TypedQuestion extends Question {
  final InputMode inputMode;

  /// Every accepted spelling of the right answer, e.g. ["0.5", "1/2"].
  final List<String> answers;

  TypedQuestion({
    required super.id,
    required super.subject,
    required super.topic,
    required super.questionText,
    super.explanation,
    required this.inputMode,
    required this.answers,
  }) : assert(answers.isNotEmpty, 'A typed question needs an answer');

  factory TypedQuestion.fromJson(Map<String, dynamic> json) {
    final modeName = json['inputMode'] as String? ?? 'text';
    final mode = InputMode.values.asNameMap()[modeName];
    if (mode == null) {
      throw FormatException(
        'Unknown inputMode "$modeName" in question ${json['id']}',
      );
    }

    return TypedQuestion(
      id: json['id'] as String,
      subject: json['subject'] as String,
      topic: json['topic'] as String,
      questionText: json['question'] as String,
      explanation: json['explanation'] as String?,
      inputMode: mode,
      answers: List<String>.from(json['answers'] as List),
    );
  }

   /// "  Cat " and "cat" should count as the same answer.
  static String normalize(String s) =>
      s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  @override
  bool isCorrect(Answer answer) {
    if (answer is! TypedAnswer) return false;
    final given = normalize(answer.text);
    return answers.any((a) => normalize(a) == given);
  }

  @override
  String get correctAnswer => answers.first;
}