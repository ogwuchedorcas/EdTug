import 'package:edtug/core/models/match_mode.dart';
import 'package:edtug/core/models/subject.dart';
import 'package:edtug/core/models/topic.dart';
import 'package:edtug/providers/content_provider.dart';
import 'package:edtug/screens/match_setup_screen.dart';
import 'package:edtug/screens/mode_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/question.dart';

import '../core/models/quiz_set.dart';
import '../providers/quiz_providers.dart';
import '../theme/app_background.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/primary_button.dart';
import '../theme/app_layout.dart';
import '../widgets/app_dialog.dart';
import '../widgets/secondary_button.dart';
import '../widgets/sky_header.dart';

/// Frame 18: check an AI-made set before playing it.
///
/// Tapping the bin only MARKS a question as removed (with Undo); nothing is
/// deleted until "Save & play" or "Save for later". Leaving with the back
/// button discards the marks. The set is read from setsProvider, so it
/// refreshes after saving.
class ReviewScreen extends ConsumerStatefulWidget {
  final String setId;
  final MatchMode? mode; // null = ask on the Mode screen
  const ReviewScreen({super.key, required this.setId, required this.mode});

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  final Set<String> _removed = {}; // question ids marked for removal
  bool _busy = false; // true while saving

  void _say(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Deletes the marked questions (or the whole set if none are left).
  /// Returns false if something failed.
  Future<bool> _save(QuizSet quizSet) async {
    if (_removed.isEmpty) return true;

    final keepsNone = _removed.length >= quizSet.questions.length;
    if (keepsNone) {
      final sure = await showAppConfirm(
        context,
        title: 'Delete this set?',
        message: 'You removed every question, so the whole set will be '
            'deleted. This can\'t be undone.',
        confirmLabel: 'Delete set',
        cancelLabel: 'Go back',
      );
      if (!sure || !mounted) return false;
    }

    // Grab these before the wait; `ref` must not be used if we get closed.
    final service = ref.read(quizServiceProvider);
    final container = ProviderScope.containerOf(context, listen: false);

    setState(() => _busy = true);
    try {
      if (keepsNone) {
        await service.deleteSet(widget.setId);
      } else {
        for (final id in _removed) {
          await service.deleteQuestion(setId: widget.setId, questionId: id);
        }
      }
      container.invalidate(setsProvider); // retake the "photo" of the list
      _removed.clear();
      return true;
    } catch (_) {
      if (mounted) _say('Could not save your changes. Please try again.');
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveForLater(QuizSet quizSet) async {
    if (await _save(quizSet) && mounted) Navigator.pop(context);
  }

  Future<void> _saveAndPlay(QuizSet quizSet) async {
    // Play only what's kept (the list refresh may still be on its way).
    final kept = [
      for (final q in quizSet.questions)
        if (!_removed.contains(q.id)) q,
    ];
    if (!await _save(quizSet) || !mounted) return;
    _startQuiz(quizSet, kept);
  }

  /// Plays the set by dressing it up as a Topic the existing screens understand.
  void _startQuiz(QuizSet quizSet, List<Question> questions) {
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
      questionCount: questions.length,
      contentVersion: 1,
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => widget.mode == null
            ? ModeScreen(subject: subject, topic: topic, questions: questions)
            : MatchSetupScreen(
                subject: subject,
                topic: topic,
                mode: widget.mode!,
                questions: questions,
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sets = ref.watch(setsProvider);
    final maxWidth = AppLayout.menuMaxWidth(context);

    QuizSet? quizSet;
    final list = sets.when(
      data: (l) => l,
      loading: () => null,
      error: (_, _) => null,
    );
    for (final s in list ?? <QuizSet>[]) {
      if (s.id == widget.setId) quizSet = s;
    }

    final questions = quizSet?.questions ?? const <Question>[];
    final kept = questions.where((q) => !_removed.contains(q.id)).length;

    Widget body;
    if (sets.isLoading && list == null) {
      body = const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (sets.hasError && list == null) {
      body = const Text('Could not load this set.', style: AppText.bodyMuted);
    } else if (quizSet == null) {
      body = const Text(
        'This set is no longer available.',
        style: AppText.bodyMuted,
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // "4 of 5 kept"
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: const ShapeDecoration(
              color: AppColors.successSoft,
              shape: StadiumBorder(),
            ),
            child: Text(
              '$kept of ${questions.length} kept',
              style: AppText.label.copyWith(color: AppColors.success),
            ),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < questions.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            _ReviewRow(
              question: questions[i],
              removed: _removed.contains(questions[i].id),
              onToggle: _busy
                  ? null
                  : () => setState(() {
                      final id = questions[i].id;
                      if (!_removed.remove(id)) _removed.add(id);
                    }),
            ),
          ],
        ],
      );
    }

    final set = quizSet;
    return Scaffold(
      body: AppBackground(
        backdrop: AppBackdrop.decor,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    const SkyHeader(
                      title: 'Review questions',
                      subtitle: 'AI can make mistakes. Keep the good ones — '
                          'tap the bin to remove any you don\'t want.',
                    ),
                    Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: maxWidth),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                          child: body,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (set != null)
              SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PrimaryButton(
                            label: _busy ? 'Saving...' : 'Save & play',
                            maxWidth: double.infinity,
                            // Nothing to play when every question is removed.
                            onPressed: _busy || kept == 0
                                ? null
                                : () => _saveAndPlay(set),
                          ),
                          const SizedBox(height: 16),
                          SecondaryButton(
                            label: 'Save for later',
                            maxWidth: double.infinity,
                            onPressed: _busy ? null : () => _saveForLater(set),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// v3 "Review Row": the question, its answer, a green check and a bin.
/// Removed = pink with "Undo".
class _ReviewRow extends StatelessWidget {
  final Question question;
  final bool removed;
  final VoidCallback? onToggle; // null while saving

  const _ReviewRow({
    required this.question,
    required this.removed,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4), // room for the shadow
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: BoxDecoration(
        color: removed ? AppColors.errorSoft : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: removed ? AppColors.error : AppColors.borderStrong,
          width: 2,
        ),
        boxShadow: AppShadows.chunky,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  question.questionText,
                  style: AppText.bodyStrong.copyWith(
                    color: removed
                        ? AppColors.textSecondary
                        : AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  removed
                      ? 'Removed — tap undo to keep'
                      : 'Answer: ${question.correctAnswer}',
                  style: AppText.caption.copyWith(
                    color: removed ? AppColors.error : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (removed)
            Material(
              color: AppColors.surface,
              shape: const StadiumBorder(
                side: BorderSide(color: AppColors.error, width: 2),
              ),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: onToggle,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Text(
                    'Undo',
                    style: AppText.label.copyWith(color: AppColors.error),
                  ),
                ),
              ),
            )
          else ...[
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: AppColors.success,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 20,
                color: AppColors.textInverse,
              ),
            ),
            const SizedBox(width: 10),
            Material(
              color: AppColors.surface,
              shape: const CircleBorder(
                side: BorderSide(color: AppColors.borderSubtle, width: 2),
              ),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onToggle,
                child: const SizedBox(
                  width: 44,
                  height: 44,
                  child: Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
