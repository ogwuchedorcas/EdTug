import 'package:edtug/core/online/online_match_state.dart';
import 'package:edtug/providers/online_match_provider.dart';
import 'package:edtug/providers/question_providers.dart';
import 'package:edtug/screens/online_match_screen.dart';
import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/avatar.dart';
import 'package:edtug/widgets/primary_button.dart';
import 'package:edtug/widgets/screen_frame.dart';
import 'package:edtug/widgets/secondary_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Finds a topic's friendly name and its subject's name from the topic id.
final _topicInfoProvider =
    FutureProvider.family<({String subject, String topic})?, String>((
      ref,
      topicId,
    ) async {
      final repo = ref.read(questionRepositoryProvider);
      for (final subject in await repo.getSubjects()) {
        for (final topic in await repo.getTopics(subject.id)) {
          if (topic.id == topicId) {
            return (subject: subject.name, topic: topic.name);
          }
        }
      }
      return null;
    });

String _length(int ms) {
  final total = ms ~/ 1000;
  final m = total ~/ 60;
  final s = (total % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

/// Frames 35 (host) and 36 (guest).
class OnlineWaitingScreen extends ConsumerWidget {
  const OnlineWaitingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(onlineMatchProvider);
    final notifier = ref.read(onlineMatchProvider.notifier);
    final room = s.room;
    ref.listen<OnlinePhase>(onlineMatchProvider.select((x) => x.phase), (
      prev,
      next,
    ) {
      if (next == OnlinePhase.playing) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const OnlineMatchScreen()),
        );
      }
    });

    return PopScope(
      // Going back (button or system) leaves the room.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) notifier.leave();
      },
      child: Scaffold(
        body: ScreenFrame(
          backdrop: AppBackdrop.decor,
          showBackButton: true,
          horizontalPadding: 24,
          child: _body(context, ref, s, room),
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    WidgetRef ref,
    OnlineMatchState s,
    dynamic room,
  ) {
    final notifier = ref.read(onlineMatchProvider.notifier);

    if (s.phase == OnlinePhase.failed) {
      return Center(
        child: Text(
          s.failure ?? 'Something went wrong.',
          textAlign: TextAlign.center,
          style: AppText.body,
        ),
      );
    }
    if (room == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (s.phase == OnlinePhase.playing) {
      // TEMPORARY until the online match screen exists.
      return const Center(
        child: Text(
          'The match has started!\n(The match screen is built next.)',
          textAlign: TextAlign.center,
          style: AppText.body,
        ),
      );
    }

    final host = room.host;
    final guest = room.guest;
    final hostReady = room.readyUids.contains(host.uid);
    final guestReady = guest != null && room.readyUids.contains(guest.uid);
    final bothReady = hostReady && guestReady;
    final iAmHost = s.iAmHost;
    final info = ref.watch(_topicInfoProvider(room.topicId)).value;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 40),
                const Text('Waiting room', style: AppText.title),
                const SizedBox(height: 8),
                Text(
                  guest == null
                      ? 'Share the code with your friend.'
                      : (iAmHost
                            ? 'Your friend is here. Start when you\'re both ready.'
                            : 'Tap ready when you\'re set.'),
                  style: AppText.body,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Text('Room', style: AppText.label),
                    const SizedBox(width: 10),
                    _Pill(
                      text: s.code ?? '',
                      color: AppColors.ink,
                      light: true,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _MatchCard(
                  chips: [
                    if (info != null) info.subject,
                    info?.topic ?? room.topicId,
                    _length(room.durationMs),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  'Players (${guest == null ? 1 : 2}/2)',
                  style: AppText.label,
                ),
                const SizedBox(height: 10),
                _PlayerCard(
                  seat: host,
                  subtitle: iAmHost ? 'Host · you' : 'Host',
                  ready: hostReady,
                  border: AppColors.coral,
                ),
                const SizedBox(height: 12),
                if (guest != null)
                  _PlayerCard(
                    seat: guest,
                    subtitle: iAmHost ? 'Joined with code' : 'You',
                    ready: guestReady,
                    border: AppColors.violet,
                  )
                else
                  const _EmptySeat(),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Text(
                    'You\'ll each get different questions: fastest correct '
                    'answers pull hardest!',
                    style: AppText.body.copyWith(fontSize: 14),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
        if (iAmHost)
          PrimaryButton(
            label: 'Start the tug',
            onPressed: bothReady ? notifier.hostStart : null,
          )
        else if (guestReady)
          const PrimaryButton(
            label: 'Waiting for host to start...',
            onPressed: null,
          )
        else
          PrimaryButton(
            label: 'I\'m ready',
            onPressed: room.pendingRoundId != null ? notifier.readyUp : null,
          ),
        const SizedBox(height: 14),
        SecondaryButton(
          label: 'Leave room',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(height: 40),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  final bool light; // light text on a dark pill

  const _Pill({required this.text, required this.color, this.light = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        text,
        style: AppText.chip.copyWith(
          color: light ? Colors.white : AppColors.ink,
        ),
      ),
    );
  }
}

class _MatchCard extends StatelessWidget {
  final List<String> chips;
  const _MatchCard({required this.chips});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Match', style: AppText.label),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final c in chips)
                _Pill(text: c, color: const Color(0xFFF3E6D3)),
            ],
          ),
        ],
      ),
    );
  }
}

class _PlayerCard extends StatelessWidget {
  final dynamic seat; // OnlineSeat
  final String subtitle;
  final bool ready;
  final Color border;

  const _PlayerCard({
    required this.seat,
    required this.subtitle,
    required this.ready,
    required this.border,
  });

  @override
  Widget build(BuildContext context) {
    final avatar = AvatarPicker.byId(seat.avatarId as String);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border, width: 3),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: avatar.color,
              shape: BoxShape.circle,
            ),
            child: Text(avatar.emoji, style: const TextStyle(fontSize: 26)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(seat.name as String, style: AppText.label),
                const SizedBox(height: 2),
                Text(subtitle, style: AppText.body.copyWith(fontSize: 13)),
              ],
            ),
          ),
          _Pill(
            text: ready ? '✓ Ready' : 'Not ready',
            color: ready ? const Color(0xFFCFEBD9) : const Color(0xFFF3E6D3),
          ),
        ],
      ),
    );
  }
}

class _EmptySeat extends StatelessWidget {
  const _EmptySeat();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        'Waiting for a friend to join...',
        textAlign: TextAlign.center,
        style: AppText.body.copyWith(fontSize: 14),
      ),
    );
  }
}
