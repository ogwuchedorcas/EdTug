import 'dart:async';

import 'package:edtug/core/models/subject.dart';
import 'package:edtug/core/models/topic.dart';
import 'package:edtug/core/online/online_match_state.dart';
import 'package:edtug/providers/content_provider.dart';
import 'package:edtug/providers/online_match_provider.dart';
import 'package:edtug/providers/profile_providers.dart';
import 'package:edtug/screens/online_waiting_room.dart';
import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/game_length_slider.dart';
import 'package:edtug/widgets/primary_button.dart';
import 'package:edtug/widgets/screen_frame.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';


/// Frame 31: pick the topic and length, then create the room.
class OnlineCreateScreen extends ConsumerStatefulWidget {
  const OnlineCreateScreen({super.key});

  @override
  ConsumerState<OnlineCreateScreen> createState() => _OnlineCreateScreenState();
}

class _OnlineCreateScreenState extends ConsumerState<OnlineCreateScreen> {
  Subject? _subject; // null = the first subject
  Topic? _topic; // null = the first topic of the subject
  int _lengthIndex = 2; // starts on 2:00
  bool _busy = false;
  String? _error;

  Future<void> _create(Topic topic) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    final me = ref
        .read(profileProvider)
        .when(data: (p) => p, loading: () => null, error: (_, _) => null);

    try {
      await ref
          .read(onlineMatchProvider.notifier)
          .hostRoom(
            name: me?.nickname ?? 'Player',
            avatarId: me?.avatarId ?? 'fox',
            topicId: topic.id,
            contentVersion: topic.contentVersion.toString(),
            duration: GameLengthSlider.options[_lengthIndex],
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not reach the server. Check your connection.';
      });
      return;
    }
    if (!mounted) return;

    final s = ref.read(onlineMatchProvider);
    if (s.phase == OnlinePhase.failed) {
      setState(() {
        _busy = false;
        _error = s.failure ?? 'Could not create the room.';
      });
      return;
    }
    setState(() => _busy = false);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const OnlineWaitingScreen()),
    );
  }

  Future<void> _pickTopic(List<Topic> topics) async {
    final picked = await showModalBottomSheet<Topic>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final t in topics)
              ListTile(
                title: Text(t.name),
                subtitle: Text('${t.questionCount} questions'),
                onTap: () => Navigator.pop(ctx, t),
              ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _topic = picked);
  }

  @override
  Widget build(BuildContext context) {
    final subjects = ref.watch(subjectsProvider);

    return Scaffold(
      body: ScreenFrame(
        backdrop: AppBackdrop.decor,
        showBackButton: true,
        horizontalPadding: 24,
        child: subjects.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Text('Could not load subjects: $e', style: AppText.body),
          ),
          data: (subjectList) {
            if (subjectList.isEmpty) {
              return const Center(
                child: Text('No subjects available.', style: AppText.body),
              );
            }
            final subject = _subject ?? subjectList.first;
            final topics = ref.watch(topicsProvider(subject.id));

            return topics.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Text('Could not load topics: $e', style: AppText.body),
              ),
              data: (topicList) {
                if (topicList.isEmpty) {
                  return const Center(
                    child: Text('No topics in this subject.', style: AppText.body),
                  );
                }
                final topic = (_topic != null && _topic!.subjectId == subject.id)
                    ? _topic!
                    : topicList.first;
                return _form(subjectList, subject, topicList, topic);
              },
            );
          },
        ),
      ),
    );
  }

  Widget _form(
    List<Subject> subjects,
    Subject subject,
    List<Topic> topics,
    Topic topic,
  ) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 40),
                const Text('Create a room', style: AppText.title),
                const SizedBox(height: 8),
                const Text(
                  'Both players get questions from this topic.',
                  style: AppText.body,
                ),
                const SizedBox(height: 24),
                const Text('Subject', style: AppText.label),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final s in subjects)
                      _Chip(
                        label: s.name,
                        selected: s.id == subject.id,
                        onTap: () => setState(() {
                          _subject = s;
                          _topic = null;
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 22),
                const Text('Topic', style: AppText.label),
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: () => _pickTopic(topics),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.ink, width: 3),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(topic.name, style: AppText.label),
                              const SizedBox(height: 2),
                              Text(
                                '${topic.questionCount} questions available',
                                style: AppText.body.copyWith(fontSize: 13),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          'Change',
                          style: AppText.body.copyWith(
                            fontSize: 14,
                            color: AppColors.ink,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                GameLengthSlider(
                  index: _lengthIndex,
                  onChanged: (i) => setState(() => _lengthIndex = i),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.wrong,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Text(_error!, style: AppText.onDark),
                  ),
                ],
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
        PrimaryButton(
          label: _busy ? 'Creating...' : 'Create room',
          onPressed: _busy ? null : () => _create(topic),
        ),
        const SizedBox(height: 40),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.ink : Colors.white,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: AppColors.ink, width: 2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              const Icon(Icons.check, size: 16, color: Colors.white),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: AppText.chip.copyWith(
                color: selected ? Colors.white : AppColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}