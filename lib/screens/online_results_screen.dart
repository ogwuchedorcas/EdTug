import 'dart:math';

import 'package:edtug/providers/online_match_provider.dart';
import 'package:edtug/theme/app_background.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/avatar.dart';
import 'package:edtug/widgets/primary_button.dart';
import 'package:edtug/widgets/screen_frame.dart';
import 'package:edtug/widgets/sunburst_underlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Online result: me on the left, my friend on the right. No rematch yet.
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
    final headline = lead > 0
        ? 'You won the tug!'
        : lead < 0
        ? '${opp.name} won the tug!'
        : "It's a tie!";
    final subline = lead > 0
        ? 'Great work'
        : lead < 0
        ? 'Good try!'
        : 'Evenly matched';
    final endedEarly = s.view?.endedEarly ?? false;

    final size = MediaQuery.sizeOf(context);
    final scale = min(max(size.width / 440, size.height / 956), 1.1);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _home(context, ref);
      },
      child: Scaffold(
        body: ScreenFrame(
          backdrop: AppBackdrop.result,
          underlay: lead > 0
              ? SunburstUnderlay(
                  asset: 'assets/images/sunburst.svg',
                  centerY: 238 * scale,
                )
              : null,
          showBackButton: false,
          child: SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(height: 60),
                Text(headline, textAlign: TextAlign.center, style: AppText.title),
                const SizedBox(height: 10),
                Text(subline, style: AppText.resultSubtitle),
                if (endedEarly) ...[
                  const SizedBox(height: 6),
                  Text(
                    'The match ended early because a connection was lost.',
                    textAlign: TextAlign.center,
                    style: AppText.body.copyWith(fontSize: 14),
                  ),
                ],
                const SizedBox(height: 36),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _PlayerResult(
                        avatarId: me.avatarId,
                        name: 'You',
                        score: s.myPoints,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(top: 38),
                      child: Text('vs', style: AppText.title),
                    ),
                    Expanded(
                      child: _PlayerResult(
                        avatarId: opp.avatarId,
                        name: opp.name,
                        score: s.opponentPoints,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 60),
                PrimaryButton(
                  label: 'Back to home',
                  height: 63,
                  maxWidth: 360,
                  onPressed: () => _home(context, ref),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayerResult extends StatelessWidget {
  final String avatarId;
  final String name;
  final int score;

  const _PlayerResult({
    required this.avatarId,
    required this.name,
    required this.score,
  });

  @override
  Widget build(BuildContext context) {
    final avatar = AvatarPicker.byId(avatarId);
    return Column(
      children: [
        Container(
          width: 100,
          height: 100,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: avatar.color, shape: BoxShape.circle),
          child: Text(avatar.emoji, style: const TextStyle(fontSize: 40)),
        ),
        const SizedBox(height: 30),
        Text('$score', style: AppText.bigNumber),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.label,
        ),
      ],
    );
  }
}