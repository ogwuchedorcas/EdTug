import 'package:edtug/core/models/match_mode.dart';
import 'package:edtug/core/models/quiz_set.dart';
import 'package:edtug/providers/content_provider.dart';
import 'package:edtug/providers/quiz_providers.dart';
import 'package:edtug/screens/notes_quiz.dart';
import 'package:edtug/screens/review_screen.dart';
import 'package:edtug/screens/upload_notes_screen.dart';
import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/subject_style.dart';
import 'package:edtug/widgets/list_row.dart';
import 'package:edtug/widgets/load_error.dart';
import 'package:edtug/widgets/primary_button.dart';
import 'package:edtug/widgets/round_back_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/subject.dart';
import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text.dart';
import 'topics_screen.dart';

/// Frame 09 Study hub: the upload card, the subjects and My Notes.
/// It's the Study tab (mode == null, no back button), and also what the
/// Home tiles open (mode chosen, with a back button).
class SubjectsScreen extends ConsumerWidget {
  /// null when shown as the Study tab: the mode is then chosen after a topic.
  final MatchMode? mode;
  const SubjectsScreen({super.key, required this.mode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjects = ref.watch(subjectsProvider);
    final maxWidth = AppLayout.menuMaxWidth(context);

    return Scaffold(
      body: AppBackground(
        backdrop: AppBackdrop.decor,
        child: SingleChildScrollView(
          child: Column(
            children: [
              _Header(showBack: mode != null, maxWidth: maxWidth),
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _UploadCard(mode: mode),
                        const SizedBox(height: 20),
                        const Text('Subjects', style: AppText.subheading),
                        const SizedBox(height: 12),
                        subjects.when(
                          loading: () => const Center(
                            child: Padding(
                              padding: EdgeInsets.all(32),
                              child: CircularProgressIndicator(),
                            ),
                          ),
                          error: (_, _) => const LoadError(what: 'subjects'),
                          data: (list) => Column(
                            children: [
                              for (var i = 0; i < list.length; i++) ...[
                                if (i > 0) const SizedBox(height: 8),
                                _SubjectRow(subject: list[i], mode: mode),
                              ],
                            ],
                          ),
                        ),
                        _MyNotes(mode: mode),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sky band with the title, rounded at the bottom.
class _Header extends StatelessWidget {
  final bool showBack;
  final double maxWidth;
  const _Header({required this.showBack, required this.maxWidth});

  @override
  Widget build(BuildContext context) {
    return HeaderBand(
      color: AppColors.sky,
      radius: 36,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showBack) ...[
                    const RoundBackButton(),
                    const SizedBox(height: 16),
                  ],
                  const Text('Study', style: AppText.title),
                  const SizedBox(height: 6),
                  const Text(
                    'Practice by subject, or turn your own notes into a quiz.',
                    style: AppText.bodyMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Got new notes?" card.
class _UploadCard extends StatelessWidget {
  final MatchMode? mode;
  const _UploadCard({required this.mode});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 4), // room for the shadow
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.borderStrong, width: 2),
        boxShadow: AppShadows.chunky,
      ),
      child: Column(
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: Image.asset(
                  'assets/images/icon_upload.png',
                  width: 48,
                  height: 48,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => Container(
                    width: 48,
                    height: 48,
                    color: AppColors.canvasAlt,
                    child: const Icon(
                      Icons.upload_file_rounded,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Got new notes?', style: AppText.subheading),
                    SizedBox(height: 2),
                    Text(
                      'Upload a PDF or paste text — we\'ll build a tug quiz.',
                      style: AppText.bodyMuted,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            label: 'Upload notes',
            maxWidth: double.infinity,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => UploadNotesScreen(mode: mode)),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubjectRow extends ConsumerWidget {
  final Subject subject;
  final MatchMode? mode;
  const _SubjectRow({required this.subject, required this.mode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Each row watches its own subject's topics to show the count.
    final count = ref
        .watch(topicsProvider(subject.id))
        .when(
          data: (t) => '${t.length} ${t.length == 1 ? 'topic' : 'topics'}',
          loading: () => '…',
          error: (_, _) => '',
        );

    return ListRow(
      leading: SubjectStyle.icon(subject.iconKey),
      title: subject.name,
      caption: count,
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TopicsScreen(subject: subject, mode: mode),
        ),
      ),
    );
  }
}

/// "My Notes": the player's AI sets. Shows nothing until there is one.
class _MyNotes extends ConsumerWidget {
  final MatchMode? mode;
  const _MyNotes({required this.mode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sets = ref.watch(setsProvider);

    return sets.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (list) {
        if (list.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 20),
            const Text('My Notes', style: AppText.subheading),
            const SizedBox(height: 12),
            for (var i = 0; i < list.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _NoteRow(quizSet: list[i], mode: mode),
            ],
          ],
        );
      },
    );
  }
}

/// One saved set. Tapping it plays straight away; the answers are only shown
/// when the player chooses Review.
class _NoteRow extends ConsumerWidget {
  final QuizSet quizSet;
  final MatchMode? mode;
  const _NoteRow({required this.quizSet, required this.mode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjects = ref
        .watch(subjectsProvider)
        .when(data: (l) => l, loading: () => null, error: (_, _) => null);
    final subject = Subject.forNotes(quizSet.subject, subjects);
    final n = quizSet.questionCount;

    void open(Widget screen) => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    void review() => open(ReviewScreen(setId: quizSet.id, mode: mode));

    return ListRow(
      leading: SubjectStyle.icon(subject.iconKey),
      title: quizSet.name,
      caption:
          '${subject.name} · $n '
          '${n == 1 ? 'question' : 'questions'}',
      footer: _ReviewLink(name: quizSet.name, onTap: review),
      // The link brings its own space at the bottom.
      padding: const EdgeInsets.fromLTRB(14, 12, 16, 4),
      onTap: n == 0
          ? review // nothing to play
          : () => open(
              notesQuizScreen(quizSet, subjects: subjects, mode: mode),
            ),
    );
  }
}

/// "Review questions", underlined, inside a note's card.
class _ReviewLink extends StatelessWidget {
  final String name; // the set's name, for screen readers
  final VoidCallback onTap;
  const _ReviewLink({required this.name, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Review questions in $name. Shows the answers.',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: onTap,
        child: Padding(
          // Extra room around the words, so a thumb can hit them.
          padding: const EdgeInsets.fromLTRB(0, 6, 16, 10),
          child: Text(
            'Review questions',
            style: AppText.label.copyWith(
              color: AppColors.playerTwo,
              decoration: TextDecoration.underline,
              decorationColor: AppColors.playerTwo,
              decorationThickness: 2,
            ),
          ),
        ),
      ),
    );
  }
}
