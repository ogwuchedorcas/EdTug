import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/firestore_quota_store.dart';
import 'auth_providers.dart';

/// AI quizzes on the free plan. The server decides (freeSetsPerMonth in
/// functions/lib/make_quiz.js); this copy is only for showing it.
const freeQuizzesPerMonth = 3;

final quotaStoreProvider = Provider<FirestoreQuotaStore>(
  (ref) => FirestoreQuotaStore(),
);

/// AI quizzes made this month by the signed-in player.
final quizzesUsedProvider = StreamProvider<int>((ref) async* {
  final uid = await ref.watch(uidProvider.future);
  final month = DateTime.now().toUtc().toIso8601String().substring(0, 7);
  yield* ref.watch(quotaStoreProvider).watchUsed(uid, month);
});
