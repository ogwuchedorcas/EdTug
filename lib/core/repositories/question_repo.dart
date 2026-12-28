import 'package:edtug/core/models/subject.dart';
import 'package:edtug/core/models/topic.dart';

import '../models/question.dart';

/// One topic's questions, together with the version they really are.
class QuestionPack {
  final int version;
  final List<Question> questions;
  const QuestionPack({required this.version, required this.questions});
}

/// Anything that can supply questions. The game only knows about this.
abstract class QuestionRepository {
  Future<List<Subject>> getSubjects();
  Future<List<Topic>> getTopics(String subjectId);

  /// The best questions available right now. Their version can differ from
  /// [Topic.contentVersion], e.g. when the newest ones can't be downloaded.
  Future<QuestionPack> getPack(String topicId);

  Future<List<Question>> getQuestions(String topicId) async =>
      (await getPack(topicId)).questions;

  /// Looks for newer content now. Never throws: without internet, what we have
  /// stays in use.
  Future<void> refresh() async {}

  /// Fires when the subjects and topics should be read again.
  Stream<void> get changes => const Stream.empty();
}

/// Thrown when content can't be found, read, or doesn't make sense
class QuestionDataException implements Exception {
  final String message;
  const QuestionDataException(this.message);

  @override
  String toString() => 'QuestionDataException: $message';
}