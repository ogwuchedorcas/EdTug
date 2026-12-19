import 'dart:typed_data';

import '../models/quiz_set.dart';

/// Everything the screens may ask of the quiz kitchen.
/// Failures are thrown as QuizFailure (see quiz_failure.dart).
abstract class QuizService {
  /// The "Your Notes" list, newest first.
  Future<List<QuizSet>> listSets();

  /// Send a file; get back a new set. Can take up to ~2 minutes.
  Future<GenerateResult> generate({
    required Uint8List fileBytes,
    required String subject,
    required String setName,
  });

  /// Review screen: remove one bad question from a set.
  Future<void> deleteQuestion({
    required String setId,
    required String questionId,
  });

  Future<void> deleteSet(String setId);
}
