import 'dart:convert';

import 'package:edtug/core/models/study_progress.dart';
import 'package:edtug/providers/profile_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps [StudyProgress] on the phone (shared_preferences). Not synced to
/// the account yet: see the to-do list.
class ProgressNotifier extends Notifier<StudyProgress> {
  static const _key = 'study_progress_v1';

  /// Set when the last finished match completed a goal; the result screen
  /// reads it. Cleared when a new match starts.
  int? justCompletedGoal;

  @override
  StudyProgress build() {
    final raw = ref.read(sharedPreferencesProvider).getString(_key);
    if (raw == null) return const StudyProgress();
    try {
      final json = jsonDecode(raw);
      if (json is Map<String, Object?>) return StudyProgress.fromJson(json);
    } catch (_) {
      // Unreadable: start fresh rather than crash.
    }
    return const StudyProgress();
  }

  void _save(StudyProgress next) {
    state = next;
    ref.read(sharedPreferencesProvider).setString(_key, jsonEncode(next.toJson()));
  }

  void matchStarted(LastStudied last) {
    justCompletedGoal = null;
    _save(state.withLastStudied(last));
  }

  void matchFinished() {
    final goal = state.goalNumber;
    final (next, completed) = state.recordFinishedMatch(DateTime.now());
    justCompletedGoal = completed ? goal : null;
    _save(next);
  }

  void setGoalTarget(int target) => _save(state.withGoalTarget(target));
}

final progressProvider = NotifierProvider<ProgressNotifier, StudyProgress>(
  ProgressNotifier.new,
);
