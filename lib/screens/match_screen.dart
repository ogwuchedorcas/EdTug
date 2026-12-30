import 'dart:async';
import 'dart:math';

import 'package:edtug/core/models/answer.dart';
import 'package:edtug/core/models/match_state.dart';
import 'package:edtug/core/models/question.dart';
import 'package:edtug/game/tug_game.dart';
import 'package:edtug/game/tug_stage.dart';
import 'package:edtug/providers/match_provider.dart';
import 'package:edtug/screens/game_over_screen.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_layout.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/answer_widgets.dart';
import 'package:edtug/widgets/app_dialog.dart';
import 'package:edtug/widgets/orientation_lock.dart';
import 'package:edtug/widgets/match_widgets.dart';
import 'package:edtug/widgets/rope_meter.dart';
import 'package:edtug/widgets/stage_glow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/svg.dart';

/// Frames 19-21 (landscape, local and vs Tugsy) and 23-26 (vs Tugsy held
/// upright).
///
/// * Local: always landscape.
/// * vs Tugsy: follows the phone. Landscape uses the local layout (with
///   Tugsy's question kept private); portrait uses the face-off layout.
///
/// The rope game ([TugGame]) is created ONCE here, above both layouts, so
/// turning the phone moves the same game to the new layout instead of
/// starting a fresh one.
class MatchScreen extends ConsumerStatefulWidget {
  const MatchScreen({super.key});

  @override
  ConsumerState<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends ConsumerState<MatchScreen> {
  final TugGame _game = TugGame();

  String? _toast; // "Dokie pulls! +1", shown for a moment after a point
  Timer? _toastTimer;

  /// When a match ends, the boys celebrate / slump on the rope for a
  /// moment before the result screen appears.
  static const _celebration = Duration(milliseconds: 1800);
  bool _resultsReady = false;
  Timer? _resultsTimer;

  @override
  void initState() {
    super.initState();
    final match = ref.read(matchProvider);
    if (match != null) _game.setLead(match.ropePosition);
    // Already over when we arrive: no celebration, straight to results.
    _resultsReady = match?.isFinished ?? false;
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _resultsTimer?.cancel();
    super.dispose();
  }

  void _showToast(String text) {
    _toastTimer?.cancel();
    setState(() => _toast = text);
    _toastTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  /// (name one, name two, avatar one, avatar two) from the match settings.
  (String, String, String, String) _names() {
    final config = ref.read(matchProvider.notifier).config;
    return (
      config?.playerOneName ?? 'You',
      config?.playerTwoName ?? 'Player 2',
      config?.playerOneAvatar ?? '🦊',
      config?.playerTwoAvatar ?? '🐸',
    );
  }

  Future<void> _askEndTug(MatchState match) async {
    final end = await showAppConfirm(
      context,
      title: 'End this tug?',
      message: _endMessage(match),
      confirmLabel: 'End tug',
    );
    if (end && mounted) ref.read(matchProvider.notifier).endTug();
  }

  String _endMessage(MatchState match) {
    final a = match.playerOne.score;
    final b = match.playerTwo.score;
    if (ref.read(matchProvider.notifier).isVsAi) {
      final where = a > b
          ? 'You\'re ahead $a–$b.'
          : a < b
          ? 'You\'re behind $a–$b.'
          : 'It\'s level at $a–$b.';
      return '$where The scores so far decide the winner.';
    }
    final (n1, n2, _, _) = _names();
    return '$n1 $a – $b $n2. The scores so far decide the winner.';
  }

  @override
  Widget build(BuildContext context) {
    // Rope position and the "+1" toast follow every score change.
    ref.listen<MatchState?>(matchProvider, (prev, next) {
      if (next == null) return;
      if (prev == null || prev.ropePosition != next.ropePosition) {
        _game.setLead(next.ropePosition);
      }
      // The match just ended: celebrate, then show the result.
      if (next.isFinished && !(prev?.isFinished ?? false)) {
        _resultsTimer?.cancel();
        _resultsTimer = Timer(_celebration, () {
          if (mounted) setState(() => _resultsReady = true);
        });
      }
      // "Tug again" started a new match.
      if (!next.isFinished && _resultsReady) {
        _resultsTimer?.cancel();
        setState(() => _resultsReady = false);
      }
      if (prev == null || next.isFinished) return;
      final (n1, n2, _, _) = _names();
      if (next.playerOne.score > prev.playerOne.score) {
        _showToast('$n1 pulls! +1');
      } else if (next.playerTwo.score > prev.playerTwo.score) {
        _showToast('$n2 pulls! +1');
      }
    });

    final match = ref.watch(matchProvider);

    // No match (we're leaving the screen): a plain background.
    if (match == null) {
      return const Scaffold(backgroundColor: AppColors.gameBg);
    }

    // A finished match shows the portrait Game Over screen. It sits outside
    // the orientation wrappers, so the phone rotates back to portrait.
    if (match.isFinished && _resultsReady) {
      return GameOverScreen(match: match);
    }

    final vsAi = ref.read(matchProvider.notifier).isVsAi;
    final (n1, n2, a1, a2) = _names();

    Widget landscape() => _LandscapeLayout(
      match: match,
      game: _game,
      vsAi: vsAi,
      nameOne: n1,
      nameTwo: n2,
      avatarOne: a1,
      avatarTwo: a2,
      toast: _toast,
      onEndTug: () => _askEndTug(match),
    );

    final Widget layout = vsAi
        ? OrientationBuilder(
            builder: (context, orientation) =>
                orientation == Orientation.portrait
                ? _PortraitLayout(
                    match: match,
                    game: _game,
                    nameOne: n1,
                    avatarOne: a1,
                    toast: _toast,
                    onEndTug: () => _askEndTug(match),
                  )
                : landscape(),
          )
        : landscape();

    final content = PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) {
          ref.read(matchProvider.notifier).clearMatch();
          return;
        }
        final leave = await showAppConfirm(
          context,
          title: 'Leave the match?',
          message: 'Your progress in this tug will be lost.',
          confirmLabel: 'Leave',
        );
        if (leave && context.mounted) Navigator.of(context).pop();
      },
      child: Stack(
        children: [
          Positioned.fill(child: layout),
          if (match.isCountingDown)
            CountdownOverlay(
              value: match.countdown,
              hint: vsAi ? 'Answer fast to out-pull Tugsy!' : 'Each player gets their own question — answer on your side!',
            ),
        ],
      ),
    );

    return vsAi
        ? AnyOrientation(child: content)
        : LandscapeOnly(child: content);
  }
}

/// "Dokie leads by 2" / "All square" (the frames' "Round 4 of 15" slot;
/// the game has no rounds).
/// What each boy does: pull during the match; at the end the winner
/// cheers and the loser slumps. On a draw both keep pulling (the Rive file
/// has no draw pose).
(TugPhase, TugPhase) _tugPhases(MatchState match) {
  if (!match.isFinished) return (TugPhase.pulling, TugPhase.pulling);
  return switch (match.winner) {
    Player.one => (TugPhase.won, TugPhase.lost),
    Player.two => (TugPhase.lost, TugPhase.won),
    null => (TugPhase.pulling, TugPhase.pulling),
  };
}

String _leadText(MatchState match, String nameOne, String nameTwo) {
  final lead = match.ropePosition;
  if (lead == 0) return 'All square';
  return lead > 0 ? '$nameOne leads by $lead' : '$nameTwo leads by ${-lead}';
}

// ── Landscape (frames 19-21) ──────────────────────────────────────────

class _LandscapeLayout extends StatelessWidget {
  final MatchState match;
  final TugGame game;
  final bool vsAi;
  final String nameOne;
  final String nameTwo;
  final String avatarOne;
  final String avatarTwo;
  final String? toast;
  final VoidCallback onEndTug;

  const _LandscapeLayout({
    required this.match,
    required this.game,
    required this.vsAi,
    required this.nameOne,
    required this.nameTwo,
    required this.avatarOne,
    required this.avatarTwo,
    required this.toast,
    required this.onEndTug,
  });

  @override
  Widget build(BuildContext context) {
    final scene = GlobalObjectKey(context); // marks the tug scene
    return Scaffold(
      backgroundColor: AppColors.gameBg,
      body: Stack(
        children: [
          StageGlow(centreOn: scene),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                // The frame is 956 x 440. Smaller screens shrink the whole stage;
                // bigger ones scale it up a little and use the extra space.
                const minStageWidth = 956.0;
                const minStageHeight = 440.0;
                const maxStageScale = 1.2;

                final scale = [
                  constraints.maxHeight / minStageHeight,
                  constraints.maxWidth / minStageWidth,
                  maxStageScale,
                ].reduce(min);
                final stageWidth = constraints.maxWidth / scale;
                final stageHeight = constraints.maxHeight / scale;

                return MediaQuery.withNoTextScaling(
                  child: SizedBox.expand(
                    child: FittedBox(
                      child: SizedBox(
                        width: stageWidth,
                        height: stageHeight,
                        child: Stack(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 290,
                                    child: _PlayerPanel(
                                      player: Player.one,
                                      progress: match.playerOne,
                                      name: nameOne,
                                      avatar: avatarOne,
                                      color: AppColors.playerOne,
                                      softColor: AppColors.playerOneSoft,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _CenterColumn(
                                      sceneKey: scene,
                                      match: match,
                                      game: game,
                                      nameOne: nameOne,
                                      nameTwo: nameTwo,
                                      toast: toast,
                                      onEndTug: onEndTug,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 290,
                                    child: vsAi
                                        ? _TugsyPanel(
                                            score: match.playerTwo.score,
                                          )
                                        : _PlayerPanel(
                                            player: Player.two,
                                            progress: match.playerTwo,
                                            name: nameTwo,
                                            avatar: avatarTwo,
                                            color: AppColors.playerTwo,
                                            softColor: AppColors.playerTwoSoft,
                                          ),
                                  ),
                                ],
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
        ],
      ),
    );
  }
}

/// Between the panels: End tug + clock, the lead, the rope and the meter.
class _CenterColumn extends StatelessWidget {
  final MatchState match;
  final TugGame game;
  final String nameOne;
  final String nameTwo;
  final String? toast;
  final VoidCallback onEndTug;
  final Key sceneKey;

  const _CenterColumn({
    required this.sceneKey,
    required this.match,
    required this.game,
    required this.nameOne,
    required this.nameTwo,
    required this.toast,
    required this.onEndTug,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            GamePillButton(onTap: onEndTug),
            const Spacer(),
            TimerPill(remaining: match.remaining),
          ],
        ),
        const SizedBox(height: 12),
        Text(_leadText(match, nameOne, nameTwo), style: AppText.labelInverse),
        const Spacer(),
        // The tug scene, Figma's size (frame 19 is about 300 x 180).
        SizedBox(
          height: 180,
          child: TugStage(
            key: sceneKey,
            game: game,
            left: _tugPhases(match).$1,
            right: _tugPhases(match).$2,
          ),
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: RopeMeter(lead: match.ropePosition),
        ),
        const SizedBox(height: 12),
        PullToast(text: toast),
        const Spacer(),
      ],
    );
  }
}

// ── Portrait vs Tugsy (frames 23-26) ──────────────────────────────────

class _PortraitLayout extends StatelessWidget {
  final MatchState match;
  final TugGame game;
  final String nameOne;
  final String avatarOne;
  final String? toast;
  final VoidCallback onEndTug;

  const _PortraitLayout({
    required this.match,
    required this.game,
    required this.nameOne,
    required this.avatarOne,
    required this.toast,
    required this.onEndTug,
  });

  @override
  Widget build(BuildContext context) {
    final scene = GlobalObjectKey(context); // marks the tug scene
    return Scaffold(
      backgroundColor: AppColors.gameBg,
      body: Stack(
        children: [
          StageGlow(centreOn: scene),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: AppLayout.menuMaxWidth(context),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      // Your card gets about half the height (enough for
                      // the question and four answers).
                      final cardHeight = (box.maxHeight * 0.5).clamp(
                        300.0,
                        440.0,
                      );
                      return Column(
                        children: [
                          Row(
                            children: [
                              GamePillButton(onTap: onEndTug),
                              Expanded(
                                child: Text(
                                  _leadText(match, nameOne, 'Tugsy'),
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.labelInverse,
                                ),
                              ),
                              TimerPill(remaining: match.remaining),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _TugsyCompactCard(score: match.playerTwo.score),
                          const SizedBox(height: 10),
                          Expanded(
                            child: Column(
                              children: [
                                Expanded(
                                  child: TugStage(
                                    key: scene,
                                    game: game,
                                    left: _tugPhases(match).$1,
                                    right: _tugPhases(match).$2,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 324,
                                  ),
                                  child: RopeMeter(lead: match.ropePosition),
                                ),
                                const SizedBox(height: 8),
                                PullToast(text: toast),
                                const SizedBox(height: 4),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: cardHeight,
                            child: _PlayerPanel(
                              player: Player.one,
                              progress: match.playerOne,
                              name: nameOne,
                              avatar: avatarOne,
                              color: AppColors.playerOne,
                              softColor: AppColors.playerOneSoft,
                              bigQuestion: true,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Pieces ────────────────────────────────────────────────────────────

/// Portrait: Tugsy's small card at the top.
class _TugsyCompactCard extends StatelessWidget {
  final int score;
  const _TugsyCompactCard({required this.score});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.playerTwo, width: 3),
      ),
      child: Column(
        children: [
          PlayerTag(
            color: AppColors.playerTwo,
            softColor: AppColors.playerTwoSoft,
            avatar: tugsyAvatar(),
            name: 'Tugsy',
            score: score,
          ),
          const SizedBox(height: 8),
          const PrivateStatus(),
        ],
      ),
    );
  }
}

/// Landscape vs Tugsy: Tugsy's side, without the question.
class _TugsyPanel extends StatelessWidget {
  final int score;
  const _TugsyPanel({required this.score});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.playerTwo, width: 3),
      ),
      child: Column(
        children: [
          PlayerTag(
            color: AppColors.playerTwo,
            softColor: AppColors.playerTwoSoft,
            avatar: tugsyAvatar(),
            name: 'Tugsy',
            score: score,
          ),
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SvgPicture.asset(
                    'assets/images/tugsy.svg',
                    width: 120,
                    height: 108,
                  ),
                  const SizedBox(height: 12),
                  const PrivateStatus(stacked: true),
                ],
              ),
            ),
          ),
        ],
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

/// One player's card: tag, question and answers (or the number pad).
class _PlayerPanel extends ConsumerStatefulWidget {
  final Player player;
  final PlayerProgress progress;
  final String name;
  final String avatar;
  final Color color;
  final Color softColor;
  final bool bigQuestion; // portrait uses the larger question text

  const _PlayerPanel({
    required this.player,
    required this.progress,
    required this.name,
    required this.avatar,
    required this.color,
    required this.softColor,
    this.bigQuestion = false,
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
    if (_feedback != null) return;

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

    // Everything else steps back while the result shows.
    return OptionState.dimmed;
  }

  Widget _buildOptions(MultipleChoiceQuestion q) {
    return Column(
      children: [
        for (var i = 0; i < q.options.length; i++)
          Expanded(
            child: OptionRow(
              letter: String.fromCharCode(65 + i), // 0 -> A, 1 -> B ...
              label: q.options[i],
              state: _stateFor(i),
              onPressed: () => _submit(ChoiceAnswer(i)),
            ),
          ),
      ],
    );
  }

  /// Typed: an answer box above the number pad.
  Widget _buildTyped(TypedQuestion q) {
    final f = _feedback;
    final (Color fill, Color border) = f == null
        ? (AppColors.surface, AppColors.borderSubtle)
        : f.wasCorrect
        ? (AppColors.successSoft, AppColors.success)
        : (AppColors.errorSoft, AppColors.error);
    final empty = _typed.isEmpty && f == null;

    final display = Container(
      height: 44,
      width: double.infinity,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: border, width: f == null ? 2 : 3),
      ),
      child: Text(
        empty ? 'Type your answer' : _typed,
        style: empty
            ? AppText.body.copyWith(color: AppColors.textDisabled)
            : AppText.heading,
      ),
    );

    return Column(
      children: [
        f != null && !f.wasCorrect ? Shake(child: display) : display,
        const SizedBox(height: 8),
        Expanded(
          child: switch (q.inputMode) {
            InputMode.number => NumberPad(
              enabled: true,
              onDigit: _onDigit,
              onBackspace: _onBackspace,
              onSubmit: _onSubmitTyped,
            ),
            InputMode.text => const Center(
              child: Text(
                'Text answers are not supported yet',
                textAlign: TextAlign.center,
                style: AppText.bodyMuted,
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
    final isTyped = question is TypedQuestion;
    final questionStyle = (isTyped || widget.bigQuestion)
        ? AppText.subheading
        : AppText.bodyStrong;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: widget.color, width: 3),
      ),
      child: Column(
        children: [
          PlayerTag(
            color: widget.color,
            softColor: widget.softColor,
            avatar: Text(widget.avatar, style: const TextStyle(fontSize: 22)),
            name: widget.name,
            score: widget.progress.score,
            plusOne: _feedback?.wasCorrect ?? false,
          ),
          const SizedBox(height: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                // The question may use up to 35% of this area. Longer text
                // shrinks to fit, so the answers always keep their room.
                final maxQuestionHeight = constraints.maxHeight * 0.35;
                return Column(
                  children: [
                    QuestionCard(
                      text: question.questionText,
                      style: questionStyle,
                      color: widget.color,
                      maxHeight: maxQuestionHeight,
                    ),
                    const SizedBox(height: 8),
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
        ],
      ),
    );
  }
}
