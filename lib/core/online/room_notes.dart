import '../models/question.dart';
import 'answer_encoder.dart';

/// A player's own quiz, on its way into or out of an online room.
///
/// The friend can't open the host's notes, so the host copies the questions
/// (with their answers) into the room, plus an answer sheet only the server
/// reads. database.rules.json checks the exact shape: change both together.
class RoomNotes {
  final String name;
  final String subjectId;
  final List<Question> questions;

  const RoomNotes({
    required this.name,
    required this.subjectId,
    required this.questions,
  });

  /// Only the questions the server can check, or null if there are none.
  RoomNotes? get playable {
    final ok = [
      for (final q in questions)
        if (answerSheetFor(q) != null) q,
    ];
    if (ok.isEmpty) return null;
    return RoomNotes(
      name: name,
      subjectId: subjectId,
      questions: ok.take(maxQuestions).toList(),
    );
  }

  static const maxQuestions = 60; // also in the rules

  /// What the friend's phone reads: rooms/{code}/questions/{id}.
  static Map<String, Object?> questionToRoom(Question q) => switch (q) {
    MultipleChoiceQuestion() => {
      'text': q.questionText,
      'type': 'mcq',
      'options': q.options,
      'correct': q.correctIndex,
    },
    TypedQuestion() => {
      'text': q.questionText,
      'type': 'typed',
      'inputMode': q.inputMode.name,
      'answers': _spellings(q),
    },
  };

  /// What the server checks points against: keys/{code}/{id}. Null when this
  /// question can't be played online.
  static Map<String, Object?>? answerSheetFor(Question q) {
    final textLength = q.questionText.length;
    if (textLength < 1 || textLength > 120) return null;
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,40}$').hasMatch(q.id)) return null;
    switch (q) {
      case MultipleChoiceQuestion():
        final fits =
            q.options.length == 4 &&
            q.options.every((o) => o.isNotEmpty && o.length <= 40);
        return fits ? {'choice': q.correctIndex} : null;
      case TypedQuestion():
        final spellings = _spellings(q);
        if (spellings.isEmpty) return null;
        return {
          'accepted': {for (final s in spellings) encodeTypedAnswer(s)!: true},
        };
    }
  }

  /// The accepted answers the server can store, 10 at most. Both phones and
  /// the answer sheet use this same list, so they always agree.
  static List<String> _spellings(TypedQuestion q) => [
    for (final a in q.answers)
      if (a.length <= 60 && encodeTypedAnswer(a) != null) a,
  ].take(10).toList();

  /// The copy in the room -> questions, oldest id first. Null if it's damaged
  /// or isn't exactly [count] questions.
  static List<Question>? questionsFromRoom(
    Object? raw, {
    required int count,
    required String subjectId,
    required String code,
  }) {
    if (raw is! Map || raw.length != count) return null;
    final ids = [for (final k in raw.keys) '$k']..sort();
    try {
      return [
        for (final id in ids)
          _fromRoom(id, raw[id] as Map, subjectId: subjectId, code: code),
      ];
    } catch (_) {
      return null; // a missing part or the wrong kind of value
    }
  }

  static Question _fromRoom(
    String id,
    Map raw, {
    required String subjectId,
    required String code,
  }) => Question.fromJson({
    'id': id,
    'subject': subjectId,
    'topic': code,
    'type': raw['type'],
    'question': raw['text'],
    if (raw['type'] == 'mcq') ...{
      'options': _list(raw['options']),
      'correctIndex': (raw['correct'] as num).toInt(),
    } else ...{
      'inputMode': raw['inputMode'],
      'answers': _list(raw['answers']),
    },
  });

  /// Firebase returns 0, 1, 2... as a List, or sometimes as a Map.
  static List<Object?> _list(Object? raw) => raw is Map
      ? [for (var i = 0; i < raw.length; i++) raw['$i'] ?? raw[i]]
      : raw as List<Object?>;
}
