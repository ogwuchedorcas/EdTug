/// What Home shows besides the menu: the streak, the current goal and the
/// last thing studied. Pure data and rules: no Flutter, no storage.
class StudyProgress {
  /// Days in a row with at least one finished match.
  final int streak;

  /// The last day a match was finished, as "yyyy-mm-dd" in local time.
  final String? lastPlayedDay;

  /// Goals are numbered 1, 2, 3...; each one asks for more matches.
  final int goalNumber;
  final int goalTarget; // matches needed for this goal
  final int goalDone; // matches finished towards it

  final LastStudied? lastStudied;

  const StudyProgress({
    this.streak = 0,
    this.lastPlayedDay,
    this.goalNumber = 1,
    this.goalTarget = 3,
    this.goalDone = 0,
    this.lastStudied,
  });

  /// Default size of each goal: gets harder, then +5 a goal after the list.
  static const _ladder = [3, 5, 8, 12, 15, 20];

  /// The suggested target for goal [number] (1-based).
  static int suggestedTarget(int number) {
    if (number <= _ladder.length) return _ladder[number - 1];
    return _ladder.last + 5 * (number - _ladder.length);
  }

  /// The choices offered when the player changes the current goal.
  List<int> get targetChoices {
    final base = suggestedTarget(goalNumber);
    final options = {3, 5, 8, 10, 12, 15, 20, 25, 30, base}
      ..removeWhere((n) => n <= goalDone);
    return options.toList()..sort();
  }

  static String dayOf(DateTime t) =>
      '${t.year.toString().padLeft(4, '0')}-'
      '${t.month.toString().padLeft(2, '0')}-'
      '${t.day.toString().padLeft(2, '0')}';

  static String _yesterdayOf(DateTime t) =>
      dayOf(DateTime(t.year, t.month, t.day - 1));

  /// The streak as Home should show it: it drops to 0 once a whole day has
  /// passed with no finished match.
  int streakOn(DateTime now) {
    final last = lastPlayedDay;
    if (last == null) return 0;
    return last == dayOf(now) || last == _yesterdayOf(now) ? streak : 0;
  }

  /// A finished match. Returns the new progress, and true if this match
  /// completed the current goal (the next, harder goal starts at 0).
  (StudyProgress, bool) recordFinishedMatch(DateTime now) {
    final today = dayOf(now);
    final int newStreak;
    if (lastPlayedDay == today) {
      newStreak = streak; // already counted today
    } else if (lastPlayedDay == _yesterdayOf(now)) {
      newStreak = streak + 1;
    } else {
      newStreak = 1; // first match, or the streak was broken
    }

    final done = goalDone + 1;
    if (done >= goalTarget) {
      final next = goalNumber + 1;
      // The next goal is the suggested size, but never easier than this one.
      final target = suggestedTarget(next) > goalTarget
          ? suggestedTarget(next)
          : goalTarget + 1;
      return (
        _copy(
          streak: newStreak,
          lastPlayedDay: today,
          goalNumber: next,
          goalTarget: target,
          goalDone: 0,
        ),
        true,
      );
    }
    return (
      _copy(streak: newStreak, lastPlayedDay: today, goalDone: done),
      false,
    );
  }

  /// The player picks a different size for the current goal. It must be
  /// more than the matches already done, or nothing changes.
  StudyProgress withGoalTarget(int target) {
    if (target <= goalDone || target < 1) return this;
    return _copy(goalTarget: target);
  }

  StudyProgress withLastStudied(LastStudied last) => _copy(lastStudied: last);

  StudyProgress _copy({
    int? streak,
    String? lastPlayedDay,
    int? goalNumber,
    int? goalTarget,
    int? goalDone,
    LastStudied? lastStudied,
  }) => StudyProgress(
    streak: streak ?? this.streak,
    lastPlayedDay: lastPlayedDay ?? this.lastPlayedDay,
    goalNumber: goalNumber ?? this.goalNumber,
    goalTarget: goalTarget ?? this.goalTarget,
    goalDone: goalDone ?? this.goalDone,
    lastStudied: lastStudied ?? this.lastStudied,
  );

  Map<String, Object?> toJson() => {
    'streak': streak,
    'lastPlayedDay': lastPlayedDay,
    'goalNumber': goalNumber,
    'goalTarget': goalTarget,
    'goalDone': goalDone,
    'lastStudied': lastStudied?.toJson(),
  };

  /// Anything missing or the wrong type falls back to a fresh start.
  factory StudyProgress.fromJson(Map<String, Object?> json) {
    int intOr(Object? v, int fallback) => v is int ? v : fallback;
    final last = json['lastStudied'];
    return StudyProgress(
      streak: intOr(json['streak'], 0),
      lastPlayedDay: json['lastPlayedDay'] is String
          ? json['lastPlayedDay'] as String
          : null,
      goalNumber: intOr(json['goalNumber'], 1),
      goalTarget: intOr(json['goalTarget'], 3),
      goalDone: intOr(json['goalDone'], 0),
      lastStudied: last is Map<String, Object?>
          ? LastStudied.fromJson(last)
          : null,
    );
  }
}

/// The topic or notes set of the last match started.
class LastStudied {
  final String subjectId;
  final String topicId; // the notes set's id when [isNotes]
  final String name;
  final bool isNotes;

  const LastStudied({
    required this.subjectId,
    required this.topicId,
    required this.name,
    required this.isNotes,
  });

  Map<String, Object?> toJson() => {
    'subjectId': subjectId,
    'topicId': topicId,
    'name': name,
    'isNotes': isNotes,
  };

  static LastStudied? fromJson(Map<String, Object?> json) {
    final s = json['subjectId'], t = json['topicId'], n = json['name'];
    if (s is! String || t is! String || n is! String) return null;
    return LastStudied(
      subjectId: s,
      topicId: t,
      name: n,
      isNotes: json['isNotes'] == true,
    );
  }
}
