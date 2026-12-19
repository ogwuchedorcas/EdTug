import 'dart:typed_data';

import '../core/models/question.dart';
import '../core/models/quiz_failure.dart';
import '../core/models/quiz_set.dart';
import '../core/services/quiz_service.dart';

/// What the stand-in should pretend happens on the next generate().
enum FakeScenario {
  success,
  notSignedIn,
  badNotes,
  quotaUsedUp,
  tooFewQuestions,
  unknown,
}

class FakeQuizService implements QuizService {
  /// The switch. A debug menu will change this later.
  FakeScenario scenario = FakeScenario.success;

  final List<QuizSet> _sets = [];
  int _counter = 0;

  @override
  Future<List<QuizSet>> listSets() async {
    await Future.delayed(const Duration(milliseconds: 400));
    // Newest first, like the real list.
    return List.of(_sets.reversed);
  }

  @override
  Future<GenerateResult> generate({
    required Uint8List fileBytes,
    required String subject,
    required String setName,
  }) async {
    await Future.delayed(const Duration(seconds: 3));

    switch (scenario) {
      case FakeScenario.success:
        break;
      case FakeScenario.notSignedIn:
        throw const QuizFailure(
          QuizFailureKind.notSignedIn,
          'Please sign in with Google to make quizzes from your notes.',
        );
      case FakeScenario.badNotes:
        throw const QuizFailure(
          QuizFailureKind.badNotes,
          'These notes are too short. Try at least 150 words.',
        );
      case FakeScenario.quotaUsedUp:
        throw const QuizFailure(
          QuizFailureKind.quotaUsedUp,
          'You have used all 3 sets for this month.',
        );
      case FakeScenario.tooFewQuestions:
        throw const QuizFailure(
          QuizFailureKind.tooFewQuestions,
          'We could not make enough good questions. Nothing was used up.',
        );
      case FakeScenario.unknown:
        throw const QuizFailure(
          QuizFailureKind.unknown,
          'Something went wrong. Please retry.',
        );
    }

    _counter++;
    final setId = 'fake_set_$_counter';
    final set = QuizSet(
      id: setId,
      name: setName,
      subject: subject,
      questions: _cannedQuestions(setId, subject),
      createdAt: DateTime.now(),
    );
    _sets.add(set);

    return GenerateResult(
      setId: setId,
      questionCount: set.questionCount,
      dropped: 1,
    );
  }

  @override
  Future<void> deleteQuestion({
    required String setId,
    required String questionId,
  }) async {
    final i = _sets.indexWhere((s) => s.id == setId);
    if (i == -1) return;
    final old = _sets[i];
    // QuizSet is immutable, so we build a new one without that question.
    _sets[i] = QuizSet(
      id: old.id,
      name: old.name,
      subject: old.subject,
      questions: old.questions.where((q) => q.id != questionId).toList(),
      createdAt: old.createdAt,
    );
  }

  @override
  Future<void> deleteSet(String setId) async {
    _sets.removeWhere((s) => s.id == setId);
  }

  /// Six ready-made questions: five multiple choice, one typed.
  List<Question> _cannedQuestions(String setId, String subject) {
    const mcq = [
      (
        'A farmer has 48 apples, gives away a quarter, then buys 9 more. '
            'He shares them equally among 9 friends. How many each?',
        [
          'Seven apples, with a few left over',
          'Six apples, with a few left over',
          'Five apples, with none left over',
          'Eight apples, with a few left over',
        ],
        2,
      ),
      ('What is 9 + 6?', ['14', '15', '16', '17'], 1),
      ('What is 20 - 8?', ['10', '11', '12', '13'], 2),
      ('What is 5 x 5?', ['20', '25', '30', '35'], 1),
      ('What is 18 / 3?', ['5', '6', '7', '8'], 1),
    ];

    final questions = <Question>[];
    for (var i = 0; i < mcq.length; i++) {
      final (text, options, correct) = mcq[i];
      questions.add(
        MultipleChoiceQuestion(
          id: '${setId}_${(i + 1).toString().padLeft(3, '0')}',
          subject: subject,
          topic: setId,
          questionText: text,
          options: options,
          correctIndex: correct,
        ),
      );
    }
    questions.add(
      TypedQuestion(
        id: '${setId}_006',
        subject: subject,
        topic: setId,
        questionText: 'What is 12 x 12?',
        inputMode: InputMode.number,
        answers: const ['144'],
      ),
    );
    return questions;
  }
}
