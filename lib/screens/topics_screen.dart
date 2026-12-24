import 'package:edtug/core/models/match_mode.dart';
import 'package:edtug/providers/content_provider.dart';
import 'package:edtug/screens/match_setup_screen.dart';
import 'package:edtug/screens/mode_screen.dart';
import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/subject_style.dart';
import 'package:edtug/widgets/list_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/subject.dart';
import '../core/models/topic.dart';
import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text.dart';
import '../widgets/round_back_button.dart';

/// Frames 10-12: one subject's topics, each with a Play pill.
class TopicsScreen extends ConsumerWidget {
  final Subject subject;
  final MatchMode? mode; // null = ask on the Mode screen after the topic
  const TopicsScreen({super.key, required this.subject, required this.mode});

  void _open(BuildContext context, Topic topic) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => mode == null
          ? ModeScreen(subject: subject, topic: topic)
          : MatchSetupScreen(subject: subject, topic: topic, mode: mode!),
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topics = ref.watch(topicsProvider(subject.id));
    final maxWidth = AppLayout.menuMaxWidth(context);

    return Scaffold(
      body: AppBackground(
        backdrop: AppBackdrop.decor,
        child: SingleChildScrollView(
          child: Column(
            children: [
              _SubjectHeader(subject: subject, maxWidth: maxWidth),
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Choose a topic', style: AppText.subheading),
                        const SizedBox(height: 12),
                        topics.when(
                          loading: () => const Center(
                            child: Padding(
                              padding: EdgeInsets.all(32),
                              child: CircularProgressIndicator(),
                            ),
                          ),
                          error: (e, _) => Text(
                            'Could not load topics: $e',
                            style: AppText.bodyMuted,
                          ),
                          data: (list) => Column(
                            children: [
                              for (var i = 0; i < list.length; i++) ...[
                                if (i > 0) const SizedBox(height: 8),
                                _TopicRow(
                                  topic: list[i],
                                  onTap: () => _open(context, list[i]),
                                ),
                              ],
                            ],
                          ),
                        ),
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

/// The band in the subject's colour: back button, icon, name, hint.
class _SubjectHeader extends StatelessWidget {
  final Subject subject;
  final double maxWidth;
  const _SubjectHeader({required this.subject, required this.maxWidth});

  @override
  Widget build(BuildContext context) {
    return HeaderBand(
      color: SubjectStyle.colorFor(subject),
      radius: 32,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const RoundBackButton(),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: SubjectStyle.icon(subject.iconKey, size: 52),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              subject.name,
                              style: AppText.titleInverse,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Pick a topic, then tap Play to start a tug',
                              style: AppText.bodyInverse,
                            ),
                          ],
                        ),
                      ),
                    ],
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

/// v3 "Topic Row": name and question count, with a yellow Play pill.
/// (The frame also shows a difficulty; the game has none, so it's left out.)
class _TopicRow extends StatelessWidget {
  final Topic topic;
  final VoidCallback onTap;
  const _TopicRow({required this.topic, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final n = topic.questionCount;
    return ListRow(
      title: topic.name,
      caption: '$n ${n == 1 ? 'question' : 'questions'}',
      padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
      onTap: onTap,
      trailing: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.sun,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(color: AppColors.borderStrong, width: 2),
        ),
        child: const Text('Play', style: AppText.label),
      ),
    );
  }
}
