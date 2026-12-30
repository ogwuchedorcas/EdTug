import 'dart:async';

import 'package:edtug/core/online/online_match_state.dart';
import 'package:edtug/game/tug_game.dart';
import 'package:edtug/game/tug_stage.dart';
import 'package:edtug/providers/online_match_provider.dart';
import 'package:edtug/screens/online_results_screen.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_layout.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/app_dialog.dart';
import 'package:edtug/widgets/avatar.dart';
import 'package:edtug/widgets/match_widgets.dart';
import 'package:edtug/widgets/online_answer_panel.dart';
import 'package:edtug/widgets/primary_button.dart';
import 'package:edtug/widgets/rope_meter.dart';
import 'package:edtug/widgets/secondary_button.dart';
import 'package:edtug/widgets/stage_glow.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Frames 37-40: the online match, portrait. My friend's small card is on
/// top (their question stays private), the rope in the middle, my card at
/// the bottom.
class OnlineMatchScreen extends ConsumerStatefulWidget {
  const OnlineMatchScreen({super.key});

  @override
  ConsumerState<OnlineMatchScreen> createState() => _OnlineMatchScreenState();
}

class _OnlineMatchScreenState extends ConsumerState<OnlineMatchScreen> {
  TugGame _game = TugGame(); // a new one for every round
  final _scene = GlobalKey(); // marks the tug scene, for the glow
  Timer? _toastTimer;
  String? _toast;
  bool _showResults = false;

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }

  void _showToast(String text) {
    _toastTimer?.cancel();
    setState(() => _toast = text);
    _toastTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  Future<void> _home() async {
    final notifier = ref.read(onlineMatchProvider.notifier);
    Navigator.of(context).popUntil((r) => r.isFirst);
    await notifier.leave();
  }

  Future<void> _confirmLeave() async {
    final ok = await showAppConfirm(
      context,
      title: 'Leave the match?',
      message:
          'Your friend can keep playing. If you leave, they can end the '
          'match after 45 seconds.',
      confirmLabel: 'Leave',
    );
    if (ok && mounted) await _home();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(onlineMatchProvider);

    ref.listen<OnlineMatchState>(onlineMatchProvider, (prev, next) {
      if (prev == null) return;
      if (prev.phase == OnlinePhase.finished &&
          next.phase == OnlinePhase.playing) {
        // "Tug again": start this screen afresh.
        _toastTimer?.cancel();
        setState(() {
          _game = TugGame();
          _toast = null;
          _showResults = false;
        });
        return;
      }
      if (next.myLead != prev.myLead) _game.setLead(next.myLead);
      if (next.opponentPoints > prev.opponentPoints) {
        _showToast('${next.opponent?.name ?? 'Your friend'} pulls! +1');
      } else if (next.myPoints > prev.myPoints) {
        _showToast('Nice pull! +1');
      }
    });

    if (s.phase == OnlinePhase.finished) {
      final endedEarly = s.view?.endedEarly ?? false;
      if (endedEarly && !_showResults) {
        return _EndedScreen(
          state: s,
          onResults: () => setState(() => _showResults = true),
          onHome: _home,
        );
      }
      final countdown = s.again.countdown;
      return Stack(
        children: [
          const Positioned.fill(child: OnlineResultScreen()),
          if (countdown != null)
            CountdownOverlay(value: countdown, hint: 'Get ready to tug again!'),
        ],
      );
    }
    if (s.phase == OnlinePhase.failed) {
      return Scaffold(
        backgroundColor: AppColors.gameBg,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  s.failure ?? 'Something went wrong.',
                  textAlign: TextAlign.center,
                  style: AppText.bodyInverse,
                ),
                const SizedBox(height: 24),
                SecondaryButton(label: 'Back to home', onPressed: _home),
              ],
            ),
          ),
        ),
      );
    }
    if (s.phase != OnlinePhase.playing) {
      return const Scaffold(backgroundColor: AppColors.gameBg);
    }

    final opp = s.opponent;
    final oppAvatar = opp == null
        ? '🐸'
        : AvatarPicker.byId(opp.avatarId).emoji;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        backgroundColor: AppColors.gameBg,
        body: Stack(
          children: [
            StageGlow(centreOn: _scene),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: AppLayout.menuMaxWidth(context),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final panelHeight = (box.maxHeight * 0.5).clamp(
                          300.0,
                          470.0,
                        );
                        return Column(
                          children: [
                            Row(
                              children: [
                                GamePillButton(
                                  label: 'Leave',
                                  onTap: _confirmLeave,
                                ),
                                Expanded(
                                  child: Center(
                                    child: _ConnectionPill(
                                      connected: s.connected,
                                    ),
                                  ),
                                ),
                                TimerPill(remaining: s.remaining),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (s.opponentLost) ...[
                              _LostBanner(
                                name: opp?.name ?? 'Your friend',
                                secondsLeft: ((s.whistleInMs ?? 0) / 1000)
                                    .ceil(),
                              ),
                              const SizedBox(height: 8),
                            ],
                            _OpponentCard(
                              name: opp?.name ?? 'Friend',
                              avatar: oppAvatar,
                              score: s.opponentPoints,
                              lost: s.opponentLost,
                            ),
                            const SizedBox(height: 10),
                            Expanded(
                              child: Column(
                                children: [
                                  // I'm red (left); my friend is blue.
                                  Expanded(
                                    child: TugStage(key: _scene, game: _game),
                                  ),
                                  const SizedBox(height: 6),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 324,
                                    ),
                                    // I'm the red side, so my lead pulls
                                    // the marker my way.
                                    child: RopeMeter(lead: s.myLead),
                                  ),
                                  const SizedBox(height: 8),
                                  PullToast(text: _toast),
                                  const SizedBox(height: 4),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              height: panelHeight,
                              child: const OnlineAnswerPanel(),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            if (!s.connected) _ReconnectOverlay(onLeave: _confirmLeave),
          ],
        ),
      ),
    );
  }
}

/// "● Connected" / "● Reconnecting…" in the top bar.
class _ConnectionPill extends StatelessWidget {
  final bool connected;
  const _ConnectionPill({required this.connected});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: const ShapeDecoration(
        color: AppColors.gameBgLight,
        shape: StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: connected ? AppColors.grass : AppColors.accent,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            connected ? 'Connected' : 'Reconnecting…',
            style: AppText.labelInverse,
          ),
        ],
      ),
    );
  }
}

/// My friend's small card: name tag, score, and their status. Their
/// question is never shown.
class _OpponentCard extends StatelessWidget {
  final String name;
  final String avatar;
  final int score;
  final bool lost;

  const _OpponentCard({
    required this.name,
    required this.avatar,
    required this.score,
    required this.lost,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.playerTwo, width: 3),
      ),
      child: Column(
        children: [
          PlayerTag(
            color: AppColors.playerTwo,
            softColor: AppColors.playerTwoSoft,
            avatar: Text(avatar, style: const TextStyle(fontSize: 22)),
            name: name,
            score: score,
          ),
          const SizedBox(height: 8),
          PrivateStatus(
            status: lost ? 'Connection lost' : 'Playing',
            statusColor: lost ? AppColors.error : AppColors.playerTwo,
            statusBackground: lost
                ? AppColors.errorSoft
                : AppColors.playerTwoSoft,
          ),
        ],
      ),
    );
  }
}

/// The orange "lost connection" banner with the countdown.
class _LostBanner extends StatelessWidget {
  final String name;
  final int secondsLeft;
  const _LostBanner({required this.name, required this.secondsLeft});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.warning, width: 2),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.wifi_off_rounded,
            size: 20,
            color: AppColors.warning,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              "$name's connection was lost. The match ends in ${secondsLeft}s "
              "if they don't come back.",
              style: AppText.label.copyWith(color: AppColors.warning),
            ),
          ),
        ],
      ),
    );
  }
}

/// Frame 39: my own connection is down. The clock keeps running.
class _ReconnectOverlay extends StatelessWidget {
  final VoidCallback onLeave;
  const _ReconnectOverlay({required this.onLeave});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Container(
        color: AppColors.surfaceInverse.withAlpha(150),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        alignment: Alignment.center,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.accent, width: 3),
              boxShadow: AppShadows.chunky,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 40,
                  height: 40,
                  child: CircularProgressIndicator(
                    strokeWidth: 4,
                    color: AppColors.brandPrimary,
                    backgroundColor: AppColors.accentSoft,
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Reconnecting…', style: AppText.heading),
                const SizedBox(height: 8),
                const Text(
                  'The clock keeps running. If we can\'t reconnect in 45 '
                  'seconds, the match ends and the scores so far decide it.',
                  textAlign: TextAlign.center,
                  style: AppText.bodyMuted,
                ),
                const SizedBox(height: 16),
                SecondaryButton(
                  label: 'Leave match',
                  maxWidth: double.infinity,
                  onPressed: onLeave,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Frame 40: the match was ended early because a connection was lost.
class _EndedScreen extends StatelessWidget {
  final OnlineMatchState state;
  final VoidCallback onResults;
  final Future<void> Function() onHome;

  const _EndedScreen({
    required this.state,
    required this.onResults,
    required this.onHome,
  });

  @override
  Widget build(BuildContext context) {
    final opp = state.opponent;
    final avatar = opp == null ? null : AvatarPicker.byId(opp.avatarId);
    final title = state.opponentLost
        ? "${opp?.name ?? 'Your friend'}'s connection was lost"
        : 'Your connection was lost';
    final a = state.myPoints;
    final b = state.opponentPoints;
    final message = a > b
        ? 'You were ahead $a–$b, so this one counts as your win.'
        : a < b
        ? 'You were behind $a–$b when the match ended.'
        : 'It was level at $a–$b when the match ended.';

    return Scaffold(
      backgroundColor: AppColors.gameBg,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.borderStrong, width: 3),
              boxShadow: AppShadows.chunky,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (avatar != null)
                  Container(
                    width: 96,
                    height: 96,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppColors.playerTwoSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      avatar.emoji,
                      style: const TextStyle(fontSize: 48),
                    ),
                  ),
                const SizedBox(height: 12),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: AppText.heading,
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: AppText.bodyMuted,
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: 'See results',
                  maxWidth: double.infinity,
                  onPressed: onResults,
                ),
                const SizedBox(height: 12),
                SecondaryButton(
                  label: 'Back to home',
                  maxWidth: double.infinity,
                  onPressed: onHome,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
