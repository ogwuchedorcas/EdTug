import 'package:edtug/core/models/subject.dart';
import 'package:edtug/core/models/topic.dart';

import '../models/question.dart';

/// Anything that can supply questions. The game only knows about this.
abstract class QuestionRepository {
  Future<List<Subject>> getSubjects();
  Future<List<Topic>> getTopics(String subjectId);
  Future<List<Question>> getQuestions(String topicId);
}

/// Thrown when content can't be found, read, or doesn't make sense
class QuestionDataException implements Exception {
  final String message;
  const QuestionDataException(this.message);

  @override
  String toString() => 'QuestionDataException: $message';
}