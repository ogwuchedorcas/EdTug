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
import 'package:edtug/theme/app_layout.dart';
import 'package:edtug/widgets/app_chip.dart';
import 'package:edtug/widgets/inline_alert.dart';
import 'package:edtug/widgets/list_row.dart';
import 'package:edtug/widgets/load_error.dart';
import 'package:edtug/widgets/match_length_slider.dart';
import 'package:edtug/widgets/sky_header.dart';
import 'package:edtug/widgets/primary_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';


/// Frame 31: pick the topic and length, then create the room.
class OnlineCreateScreen extends ConsumerStatefulWidget {
  /// Pre-selected when coming from Mode after picking a topic.
  final Subject? initialSubject;
  final Topic? initialTopic;

  const OnlineCreateScreen({super.key, this.initialSubject, this.initialTopic});

  @override
  ConsumerState<OnlineCreateScreen> createState() => _OnlineCreateScreenState();
}

class _OnlineCreateScreenState extends ConsumerState<OnlineCreateScreen> {
  late Subject? _subject = widget.initialSubject; // null = the first subject
  late Topic? _topic = widget.initialTopic; // null = the subject's first topic
  Duration _length = const Duration(minutes: 2);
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

    final notifier = ref.read(onlineMatchProvider.notifier);
    try {
      await notifier
          .hostRoom(
            name: me?.nickname ?? 'Player',
            avatarId: me?.avatarId ?? 'fox',
            topicId: topic.id,
            duration: _length,
          )
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      // Give up for real: a late answer must not open a room behind our back.
      unawaited(notifier.leave());
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not reach the server. Check your connection.';
      });
      return;
    }
    if (!mounted) {
      unawaited(notifier.leave()); // the player went back while we were waiting
      return;
    }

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
      isScrollControlled: true,
      backgroundColor: AppColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            children: [
              const Text('Choose a topic', style: AppText.subheading),
              const SizedBox(height: 12),
              for (final t in topics) ...[
                ListRow(
                  title: t.name,
                  caption: '${t.questionCount} questions',
                  onTap: () => Navigator.pop(ctx, t),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _topic = picked);
  }

  @override
  Widget build(BuildContext context) {
    final subjects = ref.watch(subjectsProvider);

    return Scaffold(
      body: AppBackground(
        backdrop: AppBackdrop.decor,
        child: subjects.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => _loadError('subjects'),
          data: (subjectList) {
            if (subjectList.isEmpty) {
              return const Center(
                child: Text('No subjects available.', style: AppText.bodyMuted),
              );
            }
            final subject = _subject ?? subjectList.first;
            final topics = ref.watch(topicsProvider(subject.id));

            return topics.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => _loadError('topics'),
              data: (topicList) {
                if (topicList.isEmpty) {
                  return const Center(
                    child: Text('No topics in this subject.', style: AppText.bodyMuted),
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

  static const _header = SkyHeader(
    color: AppColors.grass,
    title: 'Create a room',
    subtitle: 'Both players get questions from this topic.',
  );

  /// Keeps the header, so there is still a back button.
  Widget _loadError(String what) => SingleChildScrollView(
    child: Column(
      children: [
        _header,
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: AppLayout.menuMaxWidth(context)),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: LoadError(what: what),
          ),
        ),
      ],
    ),
  );

  Widget _form(
    List<Subject> subjects,
    Subject subject,
    List<Topic> topics,
    Topic topic,
  ) {
    final maxWidth = AppLayout.menuMaxWidth(context);
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              children: [
                _header,
                Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Subject', style: AppText.label),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 10,
                            runSpacing: 6,
                            children: [
                              for (final s in subjects)
                                AppChip(
                                  label: s.name,
                                  selected: s.id == subject.id,
                                  onTap: () => setState(() {
                                    _subject = s;
                                    _topic = null;
                                  }),
                                ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          const Text('Topic', style: AppText.label),
                          const SizedBox(height: 10),
                          ListRow(
                            title: topic.name,
                            caption:
                                '${topic.questionCount} questions available',
                            onTap: () => _pickTopic(topics),
                            trailing: Text(
                              'Change',
                              style: AppText.label.copyWith(
                                color: AppColors.brandPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          MatchLengthSlider(
                            value: _length,
                            min: const Duration(seconds: 30),
                            max: const Duration(minutes: 10),
                            onChanged: (d) => setState(() => _length = d),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 16),
                            InlineAlert(
                              kind: AlertKind.error,
                              title: 'Couldn\'t create the room',
                              message: _error!,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: PrimaryButton(
                  label: _busy ? 'Creating...' : 'Create room',
                  maxWidth: double.infinity,
                  onPressed: _busy ? null : () => _create(topic),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
