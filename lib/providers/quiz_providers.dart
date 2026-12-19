import 'package:edtug/data/cloud_quiz_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/quiz_set.dart';
import '../core/services/quiz_service.dart';
import '../data/fake_quiz_service.dart';

/// Flip to false to talk to the real Cloud Function and Firestore.
const useFakeQuiz = false;

/// DEBUG ONLY: the concrete stand-in, so a debug menu can flip its scenario.
/// Delete this when the cloud version replaces the fake.
final fakeQuizServiceProvider = Provider<FakeQuizService>(
  (ref) => FakeQuizService(),
);

final quizServiceProvider = Provider<QuizService>(
  (ref) => useFakeQuiz
      ? ref.watch(fakeQuizServiceProvider)
      : CloudQuizService(),
);

/// The "Your Notes" list. After generate or delete, call
/// ref.invalidate(setsProvider) so it fetches again.
final setsProvider = FutureProvider<List<QuizSet>>(
  (ref) => ref.watch(quizServiceProvider).listSets(),
);