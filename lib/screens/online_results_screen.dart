import 'package:edtug/providers/online_match_provider.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/avatar.dart';
import 'package:edtug/widgets/result_layout.dart';
import 'package:edtug/widgets/tugsy_rive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Online result (frames 27-29 style): me on the left, my friend on the
/// right. "Tug again" starts another round once both have tapped it.
class OnlineResultScreen extends ConsumerWidget {
  const OnlineResultScreen({super.key});

  Future<void> _home(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(onlineMatchProvider.notifier);
    Navigator.of(context).popUntil((r) => r.isFirst);
    await notifier.leave();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(onlineMatchProvider);
    final me = s.me;
    final opp = s.opponent;
    if (me == null || opp == null) return const SizedBox.shrink();

    final lead = s.myLead;
    final kind = lead > 0
        ? ResultKind.won
        : lead < 0
        ? ResultKind.lost
        : ResultKind.draw;
    final (String title, String subtitle) = switch (kind) {
      ResultKind.won => ('You won the tug!', 'Great pulling, ${me.name}!'),
      ResultKind.lost => (
        '${opp.name} won this time',
        'So close! Challenge them again soon.',
      ),
      ResultKind.draw => (
        'It\'s a draw!',
        'Perfectly balanced. Rematch to break the tie?',
      ),
    };
    final endedEarly = s.view?.endedEarly ?? false;
    final myAvatar = AvatarPicker.byId(me.avatarId);
    final oppAvatar = AvatarPicker.byId(opp.avatarId);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _home(context, ref);
      },
      child: ResultLayout(
        kind: kind,
        // Online doesn't record accuracy yet, so a win is always the
        // victory jump (no trophy).
        hero: TugsyRive(
          pose: switch (kind) {
            ResultKind.won => TugsyPose.gameWon1,
            ResultKind.lost => TugsyPose.gameLost,
            ResultKind.draw => TugsyPose.gameDraw,
          },
          width: 248,
          height: 210,
        ),
        title: title,
        subtitle: subtitle,
        left: ResultSide(
          avatar: Text(myAvatar.emoji, style: const TextStyle(fontSize: 48)),
          avatarColor: AppColors.playerOneSoft,
          name: 'You',
          score: s.myPoints,
        ),
        right: ResultSide(
          avatar: Text(oppAvatar.emoji, style: const TextStyle(fontSize: 48)),
          avatarColor: AppColors.playerTwoSoft,
          name: opp.name,
          score: s.opponentPoints,
        ),
        leftWon: lead == 0 ? null : lead > 0,
        statCards: const [], // online doesn't record accuracy or combos yet
        note: endedEarly
            ? const Text(
                'The match ended early because a connection was lost.',
                textAlign: TextAlign.center,
                style: AppText.caption,
              )
            : null,
        message: s.againMessage,
        // Nobody to play with any more: no button.
        primaryLabel: s.friendLeft
            ? null
            : s.again.asked
            ? 'Waiting for ${opp.name}…'
            : 'Tug again',
        onPrimary: s.again.asked
            ? null
            : ref.read(onlineMatchProvider.notifier).tugAgain,
        onHome: () => _home(context, ref),
      ),
    );
  }
}
