import 'dart:async';

import 'package:edtug/core/engine/ai_brain.dart';
import 'package:edtug/core/models/answer.dart';
import 'package:edtug/core/models/match_config.dart';
import 'package:edtug/core/repositories/question_repo.dart';
import 'package:edtug/providers/progress_provider.dart';
import 'package:edtug/providers/question_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/engine/match_engine.dart';
import '../core/engine/question_deck.dart';
import '../core/models/match_state.dart';

class MatchNotifier extends Notifier<MatchState?> {
  /// Humans lose a moment to the answer feedback, so the AI waits as well.
  static const aiFeedbackPadding = Duration(milliseconds: 400);

  /// The 3-2-1 before play (frame 22). Each number, and "Go!", shows for
  /// one step.
  static const countdownFrom = 3;
  static const countdownStep = Duration(seconds: 1);

  late QuestionDeck _deckOne;
  late QuestionDeck _deckTwo;
  Timer? _timer;
  Timer? _aiTimer; // the AI's next answer
  AiBrain? _brain; // null when two humans are playing
  MatchConfig? _config;
  bool get isVsAi => _brain != null;

  /// The settings of the current match (null before the first match).
  MatchConfig? get config => _config;

  @override
  MatchState? build() {
    // Runs when the provider is destroyed: stop the clock.
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  void _cancelTimers() {
    _timer?.cancel();
    _aiTimer?.cancel();
  }

  void endTug() {
    final current = state;
    if (current == null || current.isFinished) return;

    _cancelTimers();
    state = MatchEngine.end(current);
  }

  void clearMatch() {
    _cancelTimers();
    state = null;
  }

  Future<void> startMatch(MatchConfig config) async {
        // Ready-made questions win; otherwise ask the repository, as before.
    final pool =
        config.questions ??
        await ref
            .read(questionRepositoryProvider)
            .getQuestions(config.topicId);
    if (pool.isEmpty) {
      throw QuestionDataException(
        'Topic "${config.topicId}" has no questions.',
      );
    }
    _config = config;
    _cancelTimers();
    ref.read(progressProvider.notifier).justCompletedGoal = null;
    _deckOne = QuestionDeck(pool);
    _deckTwo = QuestionDeck(pool);

    final opponent = config.opponent;
    _brain = opponent == null ? null : AiBrain(opponent);

    state = MatchEngine.start(
      firstForOne: _deckOne.next(),
      firstForTwo: _deckTwo.next(),
      duration: config.duration,
      countdownFrom: countdownFrom,
    );

    // Count down first; the match clock and the AI start on "Go!".
    _timer = Timer.periodic(countdownStep, (_) => _onCountdownTick());
  }

  void _onCountdownTick() {
    final current = state;
    if (current == null || !current.isCountingDown) {
      _timer?.cancel();
      return;
    }
    final updated = MatchEngine.countdownTick(current);
    state = updated;
    if (updated.isPlaying) _startPlay();
  }

  void _startPlay() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    _scheduleAiAnswer();
  }

  /// Start another match with the same topic and duration.
  Future<void> rematch() async {
    final config = _config;
    if (config == null) return;
    await startMatch(config);
  }

  void answer(Player player, Answer submitted) {
    final current = state;
    if (current == null || !current.isPlaying) return;

    final next = player == Player.one ? _deckOne.next() : _deckTwo.next();
    state = MatchEngine.answer(current, player, submitted, next);
  }

  /// Waits for the brain's delay, then answers for Player 2 and schedules
  /// the answer after that. Does nothing in a two-human match.
  void _scheduleAiAnswer() {
    final brain = _brain;
    final current = state;
    if (brain == null || current == null) return;

    final question = current.playerTwo.currentQuestion;
    _aiTimer = Timer(brain.nextDelay(question) + aiFeedbackPadding, () {
      final now = state;
      if (now == null || now.isFinished) return;

      answer(Player.two, brain.chooseAnswer(now.playerTwo.currentQuestion));
      _scheduleAiAnswer();
    });
  }

  void _onTick() {
    final current = state;
    if (current == null) return;

    final updated = MatchEngine.tick(current, const Duration(seconds: 1));
    if (updated.isFinished) {
      _cancelTimers();
      // Only a match played to the end of the clock counts for the streak
      // and the goal; "End tug" doesn't. Recorded before the result shows.
      ref.read(progressProvider.notifier).matchFinished();
    }
    state = updated;
  }
}

final matchProvider = NotifierProvider<MatchNotifier, MatchState?>(
  MatchNotifier.new,
);
