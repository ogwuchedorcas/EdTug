import 'dart:math';

import '../models/ai_profile.dart';
import '../models/answer.dart';
import '../models/question.dart';

/// Decides how long an AI player waits and what it answers.
/// Pure Dart: no timers. The notifier does the waiting.
class AiBrain {
  /// Typing a number takes longer than tapping an option.
  static const typedDelayFactor = 1.8;

  static const _numberOffsets = [-10, -2, -1, 1, 2, 10];
  static const _letters = 'abcdefghijklmnopqrstuvwxyz';

  final AiProfile profile;
  final Random _random;

  int _moodIndex = 0;
  int _answersLeftInStreak = 0;

  AiBrain(this.profile, {Random? random}) : _random = random ?? Random() {
    if (profile.moods.isEmpty) {
      throw ArgumentError('${profile.name} needs at least one mood');
    }
    for (final m in profile.moods) {
      if (m.accuracy < 0 || m.accuracy > 1) {
        throw ArgumentError('Accuracy must be between 0 and 1');
      }
      if (m.minDelay > m.maxDelay) {
        throw ArgumentError('minDelay must not exceed maxDelay');
      }
    }
    if (_hasStreaks) {
      if (profile.minStreak < 1 || profile.maxStreak < profile.minStreak) {
        throw ArgumentError('${profile.name} has an invalid streak range');
      }
      _moodIndex = _random.nextInt(profile.moods.length);
      _answersLeftInStreak = _rollStreak();
    }
  }

  bool get _hasStreaks => profile.moods.length > 1;
  AiMood get _mood => profile.moods[_moodIndex];

  int _rollStreak() =>
      profile.minStreak +
      _random.nextInt(profile.maxStreak - profile.minStreak + 1);

  /// How long to wait before answering [question], in the current mood.
  Duration nextDelay(Question question) {
    final min = _mood.minDelay.inMilliseconds;
    final max = _mood.maxDelay.inMilliseconds;
    final base = min + _random.nextInt(max - min + 1);

    final scaled = question is TypedQuestion ? base * typedDelayFactor : base;
    return Duration(milliseconds: scaled.round());
  }

  /// Answers [question], then counts the answer toward the streak.
  Answer chooseAnswer(Question question) {
    final answersCorrectly = _random.nextDouble() < _mood.accuracy;

    final answer = switch (question) {
      MultipleChoiceQuestion q => _chooseOption(q, answersCorrectly),
      TypedQuestion q => _chooseTyped(q, answersCorrectly),
    };

    _advanceStreak(); // after the answer, so it uses one mood throughout
    return answer;
  }

  ChoiceAnswer _chooseOption(MultipleChoiceQuestion q, bool correct) {
    return ChoiceAnswer(correct ? q.correctIndex : _randomWrongIndex(q));
  }

  /// A random option that is NOT the correct one.
  int _randomWrongIndex(MultipleChoiceQuestion q) {
    var index = _random.nextInt(q.options.length - 1);
    if (index >= q.correctIndex) index++;
    return index;
  }

  TypedAnswer _chooseTyped(TypedQuestion q, bool correct) {
    if (correct) return TypedAnswer(q.answers.first);
    return TypedAnswer(_nearMiss(q));
  }

  /// A believable wrong answer that is guaranteed not to be accepted.
  String _nearMiss(TypedQuestion q) {
    final target = q.answers.first;
    for (var attempt = 0; attempt < 10; attempt++) {
      final candidate = _perturb(target, q.inputMode);
      if (!q.isCorrect(TypedAnswer(candidate))) return candidate;
    }
    return '?'; // fallback: never an accepted answer
  }

  String _perturb(String target, InputMode mode) {
    if (mode == InputMode.number) {
      final n = int.tryParse(target);
      if (n != null) {
        final offset = _numberOffsets[_random.nextInt(_numberOffsets.length)];
        final result = n + offset;
        return (result < 0 ? n + offset.abs() : result).toString();
      }
    }
    // Text (or a number we can't parse): change one letter.
    if (target.isEmpty) return 'x';
    final i = _random.nextInt(target.length);
    final letter = _letters[_random.nextInt(_letters.length)];
    return target.replaceRange(i, i + 1, letter);
  }

  void _advanceStreak() {
    if (!_hasStreaks) return;

    _answersLeftInStreak--;
    if (_answersLeftInStreak > 0) return;

    final others = profile.moods.length - 1;
    _moodIndex =
        (_moodIndex + 1 + _random.nextInt(others)) % profile.moods.length;
    _answersLeftInStreak = _rollStreak();
  }
}
