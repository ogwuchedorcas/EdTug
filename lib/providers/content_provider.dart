import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/subject.dart';
import '../core/models/topic.dart';
import 'question_providers.dart';

final subjectsProvider = FutureProvider<List<Subject>>((ref) {
  return ref.watch(questionRepositoryProvider).getSubjects();
});

/// `.family` lets the provider take an argument: one topic list per subject.
final topicsProvider =
    FutureProvider.family<List<Topic>, String>((ref, subjectId) {
  return ref.watch(questionRepositoryProvider).getTopics(subjectId);
});