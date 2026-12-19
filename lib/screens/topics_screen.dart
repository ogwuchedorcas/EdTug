import 'package:edtug/core/models/match_mode.dart';
import 'package:edtug/providers/content_provider.dart';
import 'package:edtug/screens/match_setup_screen.dart';
import 'package:edtug/theme/app_background.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/models/subject.dart';
import '../core/models/topic.dart';
import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text.dart';
import '../widgets/round_back_button.dart';

class TopicsScreen extends ConsumerWidget {
  final Subject subject;
  final MatchMode mode;
  const TopicsScreen({super.key, required this.subject, required this.mode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topics = ref.watch(topicsProvider(subject.id));
    final accent = AppColors.fromHex(subject.colorHex);
    final maxWidth = AppLayout.menuMaxWidth(context);

    return Scaffold(
      body: Column(
        children: [
          _SubjectHeader(title: subject.name, color: accent),
          Expanded(
            child: AppBackground(
              backdrop: AppBackdrop.detail,
              child: topics.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Could not load topics: $e',
                      textAlign: TextAlign.center,
                      style: AppText.body,
                    ),
                  ),
                ),
                data: (list) => Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(31, 44, 31, 40),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 26),
                      itemBuilder: (context, i) => _TopicRow(
                        topic: list[i],
                        accent: accent,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => MatchSetupScreen(
                              subject: subject,
                              topic: list[i],
                              mode: mode,
                            ),
                          ),
                        ),
                      ),
                    ),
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

/// The coloured band with the back button and the subject name.
class _SubjectHeader extends StatelessWidget {
  final String title;
  final Color color;

  const _SubjectHeader({required this.title, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: color,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(31, 40, 31, 14),
          child: Row(
            children: [
              const RoundBackButton(),
              const SizedBox(width: 25),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.headerTitle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopicRow extends StatelessWidget {
  final Topic topic;
  final Color accent;
  final VoidCallback onTap;

  const _TopicRow({
    required this.topic,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.slate,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 87),
          padding: const EdgeInsets.fromLTRB(36, 12, 16, 12),
          child: Row(
            children: [
              Expanded(child: Text(topic.name, style: AppText.topicName)),
              const SizedBox(width: 12),
              _PlayPill(accent: accent),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayPill extends StatelessWidget {
  final Color accent;
  const _PlayPill({required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 37,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.playPill,
        borderRadius: BorderRadius.circular(15),
        // The solid "raised" edge, in the subject's colour.
        boxShadow: [BoxShadow(color: accent, offset: const Offset(0, 5))],
      ),
      child: const Text('Play', style: AppText.pill),
    );
  }
}
