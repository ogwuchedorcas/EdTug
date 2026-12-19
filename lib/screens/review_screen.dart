import 'package:edtug/core/models/match_mode.dart';
import 'package:edtug/core/models/subject.dart';
import 'package:edtug/core/models/topic.dart';
import 'package:edtug/providers/content_provider.dart';
import 'package:edtug/screens/match_setup_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/quiz_set.dart';
import '../providers/quiz_providers.dart';
import '../theme/app_background.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/primary_button.dart';
import '../widgets/screen_frame.dart';

// Figma colours for the question rows (consider adding these to AppColors).
const _rowMint = Color(0xFFCFEBD9);
const _rowInk = Color(0xFF1B1D2A);
const _rowCream = Color(0xFFFFF8EE);

/// Lets the player check an AI-made set and delete questions that look wrong.
/// It is opened with a set id and reads the set from setsProvider, so every
/// delete shows up here as soon as the list is refreshed.
class ReviewScreen extends ConsumerStatefulWidget {
  final String setId;
  final MatchMode mode;
  const ReviewScreen({super.key, required this.setId, required this.mode});

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  bool _busy = false; // true while a delete is in flight

  void _say(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _confirm({
    required String title,
    required String body,
    required String action,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _deleteQuestion(String questionId) async {
    if (_busy) return;
    final sure = await _confirm(
      title: 'Delete this question?',
      body: 'This can’t be undone.',
      action: 'Delete',
    );
    if (!sure || !mounted) return;

    // Grab these before the wait; `ref` must not be used if we get closed.
    final service = ref.read(quizServiceProvider);
    final container = ProviderScope.containerOf(context, listen: false);

    setState(() => _busy = true);
    try {
      await service.deleteQuestion(setId: widget.setId, questionId: questionId);
      container.invalidate(setsProvider); // retake the "photo" of the list
    } catch (_) {
      if (mounted) _say('Could not delete that question. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteSet() async {
    if (_busy) return;
    final sure = await _confirm(
      title: 'Delete this set?',
      body: 'The whole set will be removed. This can’t be undone.',
      action: 'Delete',
    );
    if (!sure || !mounted) return;

    final service = ref.read(quizServiceProvider);
    final container = ProviderScope.containerOf(context, listen: false);

    setState(() => _busy = true);
    try {
      await service.deleteSet(widget.setId);
      container.invalidate(setsProvider);
      if (mounted) Navigator.pop(context); // the set is gone: leave
    } catch (_) {
      if (mounted) _say('Could not delete the set. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Plays the set by dressing it up as a Topic the existing screens understand.
  void _startQuiz(QuizSet quizSet) {
    // The set's real Subject, if the subject list is loaded.
    final subjects = ref
        .read(subjectsProvider)
        .when(data: (l) => l, loading: () => null, error: (_, _) => null);
    Subject? found;
    for (final s in subjects ?? <Subject>[]) {
      if (s.id == quizSet.subject) found = s;
    }
    final subject =
        found ??
        Subject(
          id: quizSet.subject,
          name: quizSet.subject,
          order: 0,
          iconKey: '',
          colorHex: '#284265',
        );

    final topic = Topic(
      id: quizSet.id,
      subjectId: quizSet.subject,
      name: quizSet.name,
      order: 0,
      questionCount: quizSet.questionCount,
      contentVersion: 1,
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>  MatchSetupScreen(
          subject: subject,
          topic: topic,
          mode: widget.mode,
          questions: quizSet.questions,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sets = ref.watch(setsProvider);

    return Scaffold(
      body: ScreenFrame(
        backdrop: AppBackdrop.detail,
        horizontalPadding: 35,
        child: sets.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: Text('Could not load this set.', style: AppText.body),
          ),
          data: (list) {
            QuizSet? quizSet;
            for (final s in list) {
              if (s.id == widget.setId) quizSet = s;
            }
            if (quizSet == null) {
              return Center(
                child: Text(
                  'This set is no longer available.',
                  style: AppText.body,
                ),
              );
            }
            return _buildSet(quizSet);
          },
        ),
      ),
    );
  }

  Widget _buildSet(QuizSet quizSet) {
    final questions = quizSet.questions;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 29),
                Text(
                  'Review questions',
                  style: AppText.title.copyWith(color: AppColors.ink),
                ),
                const SizedBox(height: 4),
                Text(
                  'AI can make mistakes. Delete anything that looks wrong.',
                  style: AppText.body.copyWith(fontSize: 14),
                ),
                const SizedBox(height: 40),
                if (questions.isEmpty) ...[
                  Text('No questions left in this set.', style: AppText.body),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: _busy ? null : _deleteSet,
                    child: Text(
                      'Delete this set',
                      style: AppText.body.copyWith(
                        fontSize: 14,
                        color: AppColors.ink,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
                for (var i = 0; i < questions.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  _QuestionRow(
                    text: questions[i].questionText,
                    onDelete: _busy
                        ? null
                        : () => _deleteQuestion(questions[i].id),
                  ),
                ],
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 40),
          child: PrimaryButton(
            label: 'Start quiz',
            height: 56,
            maxWidth: 370,
            // null = disabled: nothing to play when the set is empty.
            onPressed: questions.isEmpty
                ? null
                : () => _startQuiz(quizSet), // play the set as a quiz
          ),
        ),
      ],
    );
  }
}

/// One question: mint card, thick dark border, hard shadow, trash button.
class _QuestionRow extends StatelessWidget {
  final String text;
  final VoidCallback? onDelete; // null = disabled (a delete is in flight)

  const _QuestionRow({required this.text, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 70),
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: BoxDecoration(
        color: _rowMint,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _rowInk, width: 3),
        boxShadow: const [BoxShadow(color: _rowInk, offset: Offset(0, 4))],
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: AppText.question.copyWith(fontSize: 14, color: _rowInk),
            ),
          ),
          const SizedBox(width: 8),
          Opacity(
            opacity: onDelete == null ? 0.5 : 1,
            child: Material(
              color: _rowCream,
              shape: const CircleBorder(
                side: BorderSide(color: _rowInk, width: 3),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onDelete,
                child: const SizedBox(
                  width: 44,
                  height: 44,
                  // Placeholder until the Figma trash icon is exported.
                  child: Icon(
                    Icons.delete_outline_rounded,
                    size: 22,
                    color: _rowInk,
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
