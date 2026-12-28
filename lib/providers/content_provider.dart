import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/subject.dart';
import '../core/models/topic.dart';
import '../core/repositories/question_repo.dart';
import 'question_providers.dart';

/// The repository, for a list that must be read again when content changes.
/// The old list stays on screen meanwhile.
QuestionRepository _watchContent(Ref ref) {
  final repo = ref.watch(questionRepositoryProvider);
  final sub = repo.changes.listen((_) => ref.invalidateSelf());
  ref.onDispose(sub.cancel);
  return repo;
}

/// Riverpod's own retries would show a spinner instead of the Retry button, and
/// the repository already tries the server, the saved copy and the bundled one.
Duration? _noAutoRetry(int count, Object error) => null;

final subjectsProvider = FutureProvider<List<Subject>>((ref) {
  return _watchContent(ref).getSubjects();
}, retry: _noAutoRetry);

/// `.family` lets the provider take an argument: one topic list per subject.
final topicsProvider =
    FutureProvider.family<List<Topic>, String>((ref, subjectId) {
  return _watchContent(ref).getTopics(subjectId);
}, retry: _noAutoRetry);

/// The Retry button: asks the server again now (skipping the one-minute wait
/// after a failure) and reads both lists again.
final reloadContentProvider = Provider<Future<void> Function()>((ref) {
  return () async {
    await ref.read(questionRepositoryProvider).refresh();
    ref.invalidate(subjectsProvider);
    ref.invalidate(topicsProvider);
  };
});
