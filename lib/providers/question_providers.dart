import 'package:edtug/data/firestore_question_repo.dart';
import 'package:edtug/data/local_question_repo.dart';
import 'package:edtug/core/repositories/question_repo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final questionRepositoryProvider = Provider<QuestionRepository>(
  (ref) => FirestoreQuestionRepository(fallback: LocalQuestionRepository()),
);
