import 'package:edtug/core/models/match_mode.dart';
import 'package:edtug/core/models/quiz_set.dart';
import 'package:edtug/providers/content_provider.dart';
import 'package:edtug/providers/quiz_providers.dart';
import 'package:edtug/screens/review_screen.dart';
import 'package:edtug/screens/upload_notes_screen.dart';
import 'package:edtug/theme/app_background.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/subject.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../widgets/screen_frame.dart';
import 'topics_screen.dart';

class SubjectsScreen extends ConsumerWidget {
  final MatchMode mode;
  const SubjectsScreen({super.key, required this.mode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjects = ref.watch(subjectsProvider);

    return Scaffold(
      body: ScreenFrame(
        backdrop: AppBackdrop.detail,
        horizontalPadding: 35,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 22),
              const Text('Available subjects', style: AppText.sectionTitle),
              const SizedBox(height: 40),
              subjects.when(
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (e, _) =>
                    Text('Could not load subjects: $e', style: AppText.body),
                data: (list) => Column(
                  children: [
                    for (var i = 0; i < list.length; i++) ...[
                      if (i > 0) const SizedBox(height: 34),
                      _SubjectCard(subject: list[i], mode: mode),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 40),
               _UploadCard(mode: mode),
              const SizedBox(height: 40),
               _YourNotes(mode: mode),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Got new notes?" card, matched to the Figma frame.
/// TEMPORARY: the button generates a canned set so we can see "Your Notes".
class _UploadCard extends ConsumerWidget {
  final MatchMode mode;
  const _UploadCard({required this.mode});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      // The card is 18 narrower than the subject cards on each side.
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 31, vertical: 15),
        decoration: BoxDecoration(
          color: AppColors.slate,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          children: [
            const Text(
              'Got new notes?',
              textAlign: TextAlign.center,
              style: AppText.button,
            ),
            const SizedBox(height: 5),
            const Text(
              'Upload them and we’ll build a tug quiz for you.',
              textAlign: TextAlign.center,
              style: AppText.cardCaption,
            ),
            const SizedBox(height: 17),
            Container(
              width: 197,
              height: 50,
              decoration: BoxDecoration(
                color: const Color(0xFFFF3030),
                borderRadius: BorderRadius.circular(20),
                // Solid shadow pushed 5 down, no blur: the "chunky" look.
                boxShadow: const [
                  BoxShadow(color: Color(0xFFA12E2E), offset: Offset(0, 5)),
                ],
              ),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => UploadNotesScreen(mode: mode),
                    ),
                  ),
                  child: const Center(
                    child: Text('Upload & generate', style: AppText.onDark),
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

/// The "Your Notes" section. Shows nothing until the player has a set.
class _YourNotes extends ConsumerWidget {
  const _YourNotes({required this.mode});
  final MatchMode mode;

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
            const SizedBox(height: 40),
            const Text('Your Notes', style: AppText.sectionTitle),
            const SizedBox(height: 24),
            for (var i = 0; i < list.length; i++) ...[
              if (i > 0) const SizedBox(height: 20),
              _NoteRow(quizSet: list[i], mode: mode),
            ],
          ],
        );
      },
    );
  }
}

class _NoteRow extends ConsumerWidget {
  final MatchMode mode;
  final QuizSet quizSet;
  const _NoteRow({required this.quizSet, required this.mode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Turn the subject id ("math") into its friendly name ("Math").
    final subjectName = ref
        .watch(subjectsProvider)
        .when(
          data: (list) {
            for (final s in list) {
              if (s.id == quizSet.subject) return s.name;
            }
            return quizSet.subject;
          },
          loading: () => quizSet.subject,
          error: (_, _) => quizSet.subject,
        );

    return Material(
      color: AppColors.slate,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ReviewScreen(setId: quizSet.id, mode: mode)),
        ),
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.fromLTRB(18, 10, 22, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(subjectName, style: AppText.onDark),
                    const SizedBox(height: 5),
                    Text(quizSet.name, style: AppText.onDark),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: Colors.white,
                size: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubjectCard extends ConsumerWidget {
  final Subject subject;
  final MatchMode mode;
  const _SubjectCard({required this.subject, required this.mode});

  /// Placeholder art until the icon images are exported.
  static const _icons = {'math': '➗', 'science': '⚛️', 'language_arts': '📖'};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Each card watches its own subject's topics to show the count.
    final countText = ref
        .watch(topicsProvider(subject.id))
        .when(
          data: (t) =>
              '${t.length} ${t.length == 1 ? 'topic' : 'topics'} available',
          loading: () => '…',
          error: (_, _) => '',
        );

    return Material(
      color: AppColors.slate,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => TopicsScreen(subject: subject, mode: mode)),
        ),
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.fromLTRB(18, 10, 22, 10),
          child: Row(
            children: [
              SizedBox(
                width: 50,
                child: Center(
                  child: Text(
                    _icons[subject.iconKey] ?? '📚',
                    style: const TextStyle(fontSize: 30),
                  ),
                ),
              ),
              const SizedBox(width: 29),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(subject.name, style: AppText.onDark),
                    const SizedBox(height: 5),
                    Text(countText, style: AppText.onDark),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                color: Colors.white,
                size: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
