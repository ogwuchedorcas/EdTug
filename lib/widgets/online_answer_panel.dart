import 'dart:async';

import 'package:edtug/core/models/answer.dart';
import 'package:edtug/core/models/question.dart';
import 'package:edtug/core/online/online_constants.dart';
import 'package:edtug/core/online/online_match_state.dart';
import 'package:edtug/providers/online_match_provider.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/answer_widgets.dart';
import 'package:edtug/widgets/avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A frozen record of the last tap, shown while the buttons are locked.
class _Feedback {
  final Question question;
  final Answer submitted;
  final bool wasCorrect;
  const _Feedback(this.question, this.submitted, this.wasCorrect);
}

/// My card in an online match: header with my score, the question, the answers.
class OnlineAnswerPanel extends ConsumerStatefulWidget {
  const OnlineAnswerPanel({super.key});

  @override
  ConsumerState<OnlineAnswerPanel> createState() => _OnlineAnswerPanelState();
}

class _OnlineAnswerPanelState extends ConsumerState<OnlineAnswerPanel> {
  static const maxDigits = 6;

  _Feedback? _feedback;
  String _typed = '';
  Timer? _clearTimer;

  void _submit(Answer submitted) {
    if (_feedback != null) return;
    final question = ref.read(onlineMatchProvider).question;
    if (question == null) return;

    // The notifier decides whether the tap counts (connection, clock, gap).
    final accepted = ref.read(onlineMatchProvider.notifier).answer(submitted);
    if (!accepted) return;

    setState(() {
      _feedback = _Feedback(question, submitted, question.isCorrect(submitted));
    });
    _clearTimer = Timer(const Duration(milliseconds: tapLockMs), () {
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
    if (_typed.isEmpty) return;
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
    final s = f.submitted;
    if (s is ChoiceAnswer && s.index == i) {
      return f.wasCorrect ? OptionState.correct : OptionState.wrong;
    }
    final q = f.question;
    if (!f.wasCorrect && q is MultipleChoiceQuestion && i == q.correctIndex) {
      return OptionState.reveal;
    }
    return OptionState.idle;
  }

  Widget _buildOptions(MultipleChoiceQuestion q, bool enabled) {
    return Column(
      children: [
        for (var i = 0; i < q.options.length; i++)
          Expanded(
            child: OptionRow(
              letter: String.fromCharCode(65 + i),
              label: q.options[i],
              state: _stateFor(i),
              onPressed: enabled ? () => _submit(ChoiceAnswer(i)) : null,
            ),
          ),
      ],
    );
  }

  Widget _buildTyped(TypedQuestion q, bool enabled) {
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
              enabled: enabled,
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
    final s = ref.watch(onlineMatchProvider);
    final question = _feedback?.question ?? s.question;
    if (question == null) return const SizedBox.shrink();

    final enabled =
        s.phase == OnlinePhase.playing &&
        s.connected &&
        (s.view?.isPlaying(s.nowMs) ?? false);
    final seat = s.me;
    final avatar = seat == null ? '🦊' : AvatarPicker.byId(seat.avatarId).emoji;

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Column(
        children: [
          Container(
            height: 52,
            width: double.infinity,
            color: AppColors.coral,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(avatar, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 8),
                const Expanded(child: Text('You', style: AppText.cardHeader)),
                Text('${s.myPoints}', style: AppText.cardHeader),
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
                          MultipleChoiceQuestion q => _buildOptions(q, enabled),
                          TypedQuestion q => _buildTyped(q, enabled),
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