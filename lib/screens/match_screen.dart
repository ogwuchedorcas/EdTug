import 'dart:async';
import 'dart:math';

import 'package:edtug/core/models/answer.dart';
import 'package:edtug/core/models/match_state.dart';
import 'package:edtug/game/tug_game.dart';
import 'package:edtug/providers/match_provider.dart';
import 'package:edtug/core/models/question.dart';
import 'package:edtug/screens/game_over_screen.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/answer_widgets.dart';
import 'package:edtug/widgets/orientation_lock.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MatchScreen extends ConsumerWidget {
  const MatchScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final match = ref.watch(matchProvider);

    // No match (we're leaving the screen): show a plain background and
    // don't touch the orientation.
    if (match == null) {
      return const Scaffold(backgroundColor: AppColors.navy);
    }

    // A finished match shows the portrait Game Over screen. It sits outside
    // LandscapeOnly, so the phone rotates back to portrait.
    if (match.isFinished) return GameOverScreen(match: match);

    return LandscapeOnly(
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop) {
            ref.read(matchProvider.notifier).clearMatch();
            return;
          }

          final leave = await _confirm(
            context,
            title: 'Leave the match?',
            message: 'Your progress will be lost.',
            confirmLabel: 'Leave',
          );
          if (leave && context.mounted) Navigator.of(context).pop();
        },
        child: _content(context, ref, match),
      ),
    );
  }

  Widget _content(BuildContext context, WidgetRef ref, MatchState match) {
    final match = ref.watch(matchProvider);

    if (match == null) {
      return const Scaffold(backgroundColor: AppColors.navy, body: SizedBox());
    }
    if (match.isFinished) return _ResultView(match: match);

    final notifier = ref.read(matchProvider.notifier);
    final config = notifier.config;
    final vsAi = notifier.isVsAi;

    final nameOne = config?.playerOneName ?? 'You';
    final nameTwo = config?.playerTwoName ?? 'Player 2';
    final avatarOne = config?.playerOneAvatar ?? '🦊';
    final avatarTwo = config?.playerTwoAvatar ?? '🐸';

    return Scaffold(
      backgroundColor: AppColors.navy,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            const minStageWidth =
                956.0; // two 300px cards, margins, and the middle
            const minStageHeight = 440.0;
            const maxStageScale =
                1.2; // the dial: lower = more spread on big screens
            const maxCardHeight = 420.0;

            // Scale only as much as needed to fit. Extra space becomes extra stage.
            final scale = [
              constraints.maxHeight / minStageHeight,
              constraints.maxWidth / minStageWidth,
              maxStageScale,
            ].reduce(min);
            final stageWidth = constraints.maxWidth / scale;
            final stageHeight = constraints.maxHeight / scale;

            // Cards keep a sensible height and sit centred under the top bar.
            final available = stageHeight - 100;
            final cardHeight = min(available, maxCardHeight);
            final cardTop = 64 + (available - cardHeight) / 2;

            return MediaQuery.withNoTextScaling(
              child: SizedBox.expand(
                child: FittedBox(
                  child: SizedBox(
                    width: stageWidth,
                    height: stageHeight,
                    child: Stack(
                      children: [
                        Positioned(
                          top: 20,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () async {
                                final end = await _confirm(
                                  context,
                                  title: 'End the match?',
                                  message: 'The winner will be decided by the scores so far.',
                                  confirmLabel: 'End match',
                                );
                                if (end && context.mounted) {
                                  ref.read(matchProvider.notifier).endTug();
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Text(
                                  'End tug',
                                  style: AppText.scoreName.copyWith(
                                    decoration: TextDecoration.underline,
                                    decorationColor: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 24,
                          top: cardTop,
                          width: 300,
                          height: cardHeight,
                          child: _PlayerPanel(
                            player: Player.one,
                            progress: match.playerOne,
                            name: nameOne,
                            avatar: avatarOne,
                            headerColor: AppColors.coral,
                          ),
                        ),
                        Positioned(
                          right: 24,
                          top: cardTop,
                          width: 300,
                          height: cardHeight,
                          child: _PlayerPanel(
                            player: Player.two,
                            progress: match.playerTwo,
                            name: nameTwo,
                            avatar: avatarTwo,
                            headerColor: AppColors.violet,
                            enabled: !vsAi,
                          ),
                        ),
                        Positioned(
                          left: 332,
                          right: 332,
                          top: cardTop,
                          height: cardHeight,
                          child: _MatchMiddle(
                            match: match,
                            nameOne: nameOne,
                            nameTwo: nameTwo,
                            avatarOne: avatarOne,
                            avatarTwo: avatarTwo,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A frozen record of the last tap, shown briefly before the next question.
class _Feedback {
  final Question question;
  final Answer submitted;
  final bool wasCorrect;

  const _Feedback({
    required this.question,
    required this.submitted,
    required this.wasCorrect,
  });
}

class _PlayerPanel extends ConsumerStatefulWidget {
  final Player player;
  final PlayerProgress progress;
  final String name;
  final String avatar;
  final Color headerColor;
  final bool enabled;

  const _PlayerPanel({
    required this.player,
    required this.progress,
    required this.name,
    required this.avatar,
    required this.headerColor,
    this.enabled = true,
  });

  @override
  ConsumerState<_PlayerPanel> createState() => _PlayerPanelState();
}

class _PlayerPanelState extends ConsumerState<_PlayerPanel> {
  static const feedbackDuration = Duration(milliseconds: 400);
  static const maxDigits = 6;

  _Feedback? _feedback; // non-null while a result is being shown
  String _typed = ''; // digits entered so far (typed questions only)
  Timer? _clearTimer;

  /// Any answer, tapped or typed, goes through here.
  void _submit(Answer submitted) {
    if (!widget.enabled || _feedback != null) return;

    final question = widget.progress.currentQuestion;
    setState(() {
      _feedback = _Feedback(
        question: question,
        submitted: submitted,
        wasCorrect: question.isCorrect(submitted),
      );
    });

    // The score and rope update immediately...
    ref.read(matchProvider.notifier).answer(widget.player, submitted);

    // ...and the old question stays on screen a moment longer.
    _clearTimer = Timer(feedbackDuration, () {
      if (mounted) {
        setState(() {
          _feedback = null;
          _typed = '';
        });
      }
    });
  }

  void _onDigit(String digit) {
    if (_feedback != null || _typed.length >= maxDigits) return;
    setState(() => _typed += digit);
  }

  void _onBackspace() {
    if (_feedback != null || _typed.isEmpty) return;
    setState(() => _typed = _typed.substring(0, _typed.length - 1));
  }

  void _onSubmitTyped() {
    if (_typed.isEmpty) return; // nothing entered, ignore
    _submit(TypedAnswer(_typed));
  }

  @override
  void dispose() {
    _clearTimer?.cancel();
    super.dispose();
  }

  OptionState _stateFor(int i) {
    final f = _feedback;
    if (f == null) return OptionState.idle;

    // The option the player tapped.
    final s = f.submitted;
    if (s is ChoiceAnswer && s.index == i) {
      return f.wasCorrect ? OptionState.correct : OptionState.wrong;
    }

    // They got it wrong, so show them the right one.
    final q = f.question;
    if (!f.wasCorrect && q is MultipleChoiceQuestion && i == q.correctIndex) {
      return OptionState.reveal;
    }

    return OptionState.idle;
  }

  Widget _optionAt(MultipleChoiceQuestion q, int i) => OptionRow(
    letter: String.fromCharCode(65 + i), // 0 -> A, 1 -> B ...
    label: q.options[i],
    state: _stateFor(i),
    onPressed: widget.enabled ? () => _submit(ChoiceAnswer(i)) : null,
  );

  /// Multiple choice: one row per option.
  Widget _buildOptions(MultipleChoiceQuestion q) {
    return Column(
      children: [
        for (var i = 0; i < q.options.length; i++)
          Expanded(child: _optionAt(q, i)),
      ],
    );
  }

  /// Typed: an answer box above a number pad (pad restyle comes next).
  Widget _buildTyped(TypedQuestion q) {
    final f = _feedback;
    final boxColor = f == null
        ? Colors.white
        : (f.wasCorrect ? AppColors.green : AppColors.wrong);

    final display = Container(
      height: 36,
      width: double.infinity,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: boxColor,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        _typed,
        style: TextStyle(
          fontFamily: AppText.fontFamily,
          fontSize: 22,
          color: f == null ? AppColors.ink : Colors.white,
        ),
      ),
    );

    return Column(
      children: [
        f != null && !f.wasCorrect ? Shake(child: display) : display,
        const SizedBox(height: 6),
        Expanded(
          child: switch (q.inputMode) {
            InputMode.number => NumberPad(
              enabled: widget.enabled,
              onDigit: _onDigit,
              onBackspace: _onBackspace,
              onSubmit: _onSubmitTyped,
            ),
            InputMode.text => const Center(
              child: Text(
                'Text answers are not supported yet',
                textAlign: TextAlign.center,
              ),
            ),
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Show the frozen question during feedback, otherwise the live one.
    final question = _feedback?.question ?? widget.progress.currentQuestion;

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Column(
        children: [
          Container(
            height: 52,
            width: double.infinity,
            color: widget.headerColor,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(widget.avatar, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.cardHeader,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              width: double.infinity,
              color: AppColors.beige,
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // The question may use up to 40% of this area. Longer text
                  // shrinks to fit, so the options always keep their room.
                  final maxQuestionHeight = constraints.maxHeight * 0.4;
                  final isTyped = question is TypedQuestion;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: maxQuestionHeight,
                          ),
                          child: FitText(
                            text: question.questionText,
                            style: isTyped
                                ? AppText.typedQuestion
                                : AppText.question,
                            textAlign: isTyped
                                ? TextAlign.center
                                : TextAlign.start,
                            alignment: isTyped
                                ? Alignment.topCenter
                                : Alignment.topLeft,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: switch (question) {
                          MultipleChoiceQuestion q => _buildOptions(q),
                          TypedQuestion q => _buildTyped(q),
                        },
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Scoreboard extends StatelessWidget {
  final MatchState match;
  final String nameOne;
  final String nameTwo;

  const _Scoreboard({
    required this.match,
    required this.nameOne,
    required this.nameTwo,
  });

  /// 75 seconds -> "01:15"
  String _clock(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ScoreBlock(score: match.playerOne.score, name: nameOne),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 25, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Text(_clock(match.remaining), style: AppText.clock),
        ),
        _ScoreBlock(score: match.playerTwo.score, name: nameTwo),
      ],
    );
  }
}

class _ScoreBlock extends StatelessWidget {
  final int score;
  final String name;
  const _ScoreBlock({required this.score, required this.name});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 76,
      child: Column(
        children: [
          Text('$score', style: AppText.score),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.scoreName,
          ),
        ],
      ),
    );
  }
}

/// Shows a Stay / confirm dialog. Returns true only if the player confirms.
Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Stay'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false; // tapping outside the dialog returns null
}

class _ResultView extends ConsumerWidget {
  final MatchState match;
  const _ResultView({required this.match});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title = switch (match.winner) {
      Player.one => 'Player 1 wins!',
      Player.two => 'Player 2 wins!',
      null => "It's a tie!",
    };

    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Text(
              'P1: ${match.playerOne.score}   P2: ${match.playerTwo.score}',
              style: const TextStyle(fontSize: 24),
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () => ref
                  .read(matchProvider.notifier)
                  .rematch(), // start a new match with the same questions
              child: const Text('Play Again'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).popUntil((route) => route.isFirst);
                ref.read(matchProvider.notifier).clearMatch();
              },
              child: const Text('Home'),
            ),
          ],
        ),
      ),
    );
  }
}

/// The area between the two cards: dashed line, scoreboard, and rope.
/// It stretches with the stage, so a wider screen gives a longer rope.
class _MatchMiddle extends StatefulWidget {
  final MatchState match;
  final String nameOne;
  final String nameTwo;
  final String avatarOne;
  final String avatarTwo;

  const _MatchMiddle({
    required this.match,
    required this.nameOne,
    required this.nameTwo,
    required this.avatarOne,
    required this.avatarTwo,
  });

  @override
  State<_MatchMiddle> createState() => _MatchMiddleState();
}

class _MatchMiddleState extends State<_MatchMiddle> {
  // One game for the whole match: created once, not on every rebuild.
  final TugGame _game = TugGame();

  @override
  void initState() {
    super.initState();
    _game.setLead(widget.match.ropePosition);
  }

  @override
  void didUpdateWidget(_MatchMiddle old) {
    super.didUpdateWidget(old);
    // Only when the rope position actually changes, not on every clock tick.
    if (old.match.ropePosition != widget.match.ropePosition) {
      _game.setLead(widget.match.ropePosition);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(top: 93, bottom: 9, child: GameWidget(game: _game)),
        Positioned(
          top: 32,
          left: 0,
          right: 0,
          child: Center(
            child: SizedBox(
              width: 280,
              child: _Scoreboard(
                match: widget.match,
                nameOne: widget.nameOne,
                nameTwo: widget.nameTwo,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
