import 'package:edtug/core/models/subject.dart';
import 'package:edtug/core/online/online_match_state.dart';
import 'package:edtug/providers/content_provider.dart';
import 'package:edtug/providers/online_match_provider.dart';
import 'package:edtug/providers/question_providers.dart';
import 'package:edtug/screens/online_match_screen.dart';
import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/avatar.dart';
import 'package:edtug/widgets/primary_button.dart';
import 'package:edtug/theme/app_layout.dart';
import 'package:edtug/widgets/sky_header.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/svg.dart';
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

/// Frames 32 (host, waiting for a friend), 35 (host) and 36 (guest).
class OnlineWaitingScreen extends ConsumerWidget {
  const OnlineWaitingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(onlineMatchProvider);
    final notifier = ref.read(onlineMatchProvider.notifier);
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

    final room = s.room;
    final guest = room?.guest;
    final iAmHost = s.iAmHost;
    final (String title, String subtitle) = guest == null
        ? (
            'Your room is ready',
            'Share this code with your friend so they can join.',
          )
        : (
            'Waiting room',
            iAmHost
                ? 'Your friend is here. Start when you\'re both ready.'
                : 'Tap ready when you\'re set.',
          );
    final maxWidth = AppLayout.menuMaxWidth(context);

    return PopScope(
      // Going back (button or system) leaves the room.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) notifier.leave();
      },
      child: Scaffold(
        body: AppBackground(
          backdrop: AppBackdrop.decor,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      SkyHeader(
                        color: AppColors.grass,
                        title: title,
                        subtitle: subtitle,
                      ),
                      Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: maxWidth),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                            child: _body(context, ref, s),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (room != null && s.phase != OnlinePhase.failed)
                SafeArea(
                  top: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxWidth),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                        child: _buttons(context, ref, s),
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

  Widget _buttons(BuildContext context, WidgetRef ref, OnlineMatchState s) {
    final notifier = ref.read(onlineMatchProvider.notifier);
    final room = s.room!;
    final guest = room.guest;
    final leave = SecondaryButton(
      label: guest == null && s.iAmHost ? 'Cancel room' : 'Leave room',
      maxWidth: double.infinity,
      onPressed: () => Navigator.of(context).maybePop(),
    );
    if (guest == null) return leave; // frame 32: only Cancel room

    final hostReady = room.readyUids.contains(room.host.uid);
    final guestReady = room.readyUids.contains(guest.uid);

    final Widget main;
    if (s.iAmHost) {
      main = PrimaryButton(
        label: 'Start the tug',
        maxWidth: double.infinity,
        onPressed: hostReady && guestReady ? notifier.hostStart : null,
      );
    } else if (guestReady) {
      main = const PrimaryButton(
        label: 'Waiting for host to start...',
        maxWidth: double.infinity,
        onPressed: null,
      );
    } else {
      main = PrimaryButton(
        label: 'I\'m ready',
        maxWidth: double.infinity,
        onPressed: room.pendingRoundId != null ? notifier.readyUp : null,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [main, const SizedBox(height: 16), leave],
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, OnlineMatchState s) {
    if (s.phase == OnlinePhase.failed) {
      return Text(
        s.failure ?? 'Something went wrong.',
        textAlign: TextAlign.center,
        style: AppText.bodyMuted,
      );
    }
    final room = s.room;
    if (room == null) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final host = room.host;
    final guest = room.guest;
    final hostReady = room.readyUids.contains(host.uid);
    final guestReady = guest != null && room.readyUids.contains(guest.uid);
    final iAmHost = s.iAmHost;
    final notes = room.notes;
    final info = notes == null
        ? ref.watch(_topicInfoProvider(room.topicId)).value
        : (
            subject: Subject.forNotes(
              notes.subjectId,
              ref.watch(subjectsProvider).value,
            ).name,
            topic: notes.name,
          );
    final chips = [
      if (info != null) info.subject,
      info?.topic ?? room.topicId,
      _length(room.durationMs),
    ];

    // Frame 32: the host waits for a friend with the big code card.
    if (guest == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CodeCard(code: s.code ?? ''),
          const SizedBox(height: 16),
          _ChipRow(chips: chips),
          const SizedBox(height: 16),
          const _WaitingSlot(),
        ],
      );
    }

    // Frames 35 / 36: both players are here.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('Room', style: AppText.label),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: const ShapeDecoration(
                color: AppColors.surfaceInverse,
                shape: StadiumBorder(),
              ),
              child: Text(s.code ?? '', style: AppText.labelInverse),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.borderSubtle, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Match', style: AppText.label),
              const SizedBox(height: 8),
              _ChipRow(chips: chips),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text('Players (2/2)', style: AppText.label),
        const SizedBox(height: 10),
        _PlayerCard(
          seat: host,
          subtitle: iAmHost ? 'Host · you' : 'Host',
          ready: hostReady,
          color: AppColors.playerOne,
          softColor: AppColors.playerOneSoft,
        ),
        const SizedBox(height: 12),
        _PlayerCard(
          seat: guest,
          subtitle: iAmHost ? 'Joined with code' : 'You',
          ready: guestReady,
          color: AppColors.playerTwo,
          softColor: AppColors.playerTwoSoft,
        ),
        const SizedBox(height: 16),
        const _TugsyTip(
          'You\'ll each get different questions — fastest correct answers '
          'pull hardest!',
        ),
      ],
    );
  }
}

/// Frame 32: "Room code" and the six boxes, with Copy.
class _CodeCard extends StatelessWidget {
  final String code;
  const _CodeCard({required this.code});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.borderStrong, width: 3),
        boxShadow: AppShadows.chunky,
      ),
      child: Column(
        children: [
          const Text('Room code', style: AppText.caption),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < code.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 0.8,
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(
                          color: AppColors.borderStrong,
                          width: 2,
                        ),
                      ),
                      child: Text(code[i], style: AppText.title),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'Copy code',
            maxWidth: double.infinity,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: code));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Code copied')),
                );
              }
            },
          ),
        ],
      ),
    );
  }
}

/// Small cream pills: "Math", "Fractions", "2:00".
class _ChipRow extends StatelessWidget {
  final List<String> chips;
  const _ChipRow({required this.chips});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        for (final c in chips)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: const ShapeDecoration(
              color: AppColors.surfaceSubtle,
              shape: StadiumBorder(
                side: BorderSide(color: AppColors.borderSubtle),
              ),
            ),
            child: Text(c, style: AppText.caption.copyWith(
              color: AppColors.textPrimary,
            )),
          ),
      ],
    );
  }
}

/// Frame 32's dashed "Waiting for a friend to join…" slot.
class _WaitingSlot extends StatelessWidget {
  const _WaitingSlot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle.withAlpha(180),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.borderSubtle, width: 2),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.accentSoft,
              shape: BoxShape.circle,
            ),
            child: const Text('⏳', style: TextStyle(fontSize: 22)),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Waiting for a friend to join…',
              style: AppText.bodyStrong,
            ),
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
  final Color color;
  final Color softColor;

  const _PlayerCard({
    required this.seat,
    required this.subtitle,
    required this.ready,
    required this.color,
    required this.softColor,
  });

  @override
  Widget build(BuildContext context) {
    final avatar = AvatarPicker.byId(seat.avatarId as String);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: color, width: 3),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: softColor, shape: BoxShape.circle),
            child: Text(avatar.emoji, style: const TextStyle(fontSize: 26)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  seat.name as String,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.subheading,
                ),
                Text(subtitle, style: AppText.caption),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: ShapeDecoration(
              color: ready ? AppColors.successSoft : AppColors.canvasAlt,
              shape: const StadiumBorder(),
            ),
            child: Text(
              ready ? '✓ Ready' : 'Not ready',
              style: AppText.label.copyWith(
                color: ready ? AppColors.success : AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tugsy with a speech bubble.
class _TugsyTip extends StatelessWidget {
  final String text;
  const _TugsyTip(this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.playerTwoSoft,
            shape: BoxShape.circle,
          ),
          child: SvgPicture.asset(
            'assets/images/tugsy.svg',
            width: 43.4,
            height: 39.06,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Text(text, style: AppText.body),
          ),
        ),
      ],
    );
  }
}
