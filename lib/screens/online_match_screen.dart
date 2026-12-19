import 'dart:async';
import 'dart:math';

import 'package:edtug/core/online/online_match_state.dart';
import 'package:edtug/game/tug_game.dart';
import 'package:edtug/providers/online_match_provider.dart';
import 'package:edtug/screens/online_results_screen.dart';
import 'package:edtug/theme/app_colors.dart';
import 'package:edtug/theme/app_text.dart';
import 'package:edtug/widgets/avatar.dart';
import 'package:edtug/widgets/online_answer_panel.dart';
import 'package:edtug/widgets/primary_button.dart';
import 'package:edtug/widgets/secondary_button.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

String _clock(Duration d) {
  final m = d.inMinutes.toString().padLeft(2, '0');
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

class OnlineMatchScreen extends ConsumerStatefulWidget {
  const OnlineMatchScreen({super.key});

  @override
  ConsumerState<OnlineMatchScreen> createState() => _OnlineMatchScreenState();
}

class _OnlineMatchScreenState extends ConsumerState<OnlineMatchScreen> {
  final TugGame _game = TugGame();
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
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave the match?'),
        content: const Text(
          'Your friend can keep playing. If you leave, they can end the '
          'match after 45 seconds.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Stay'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await _home();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(onlineMatchProvider);

    ref.listen<OnlineMatchState>(onlineMatchProvider, (prev, next) {
      if (prev == null) return;
      if (next.myLead != prev.myLead) _game.setLead(next.myLead);
      if (next.opponentPoints > prev.opponentPoints) {
        _showToast(
          '${next.opponent?.name ?? 'Your friend'} pulls! +1, keep going',
        );
      }
    });

    if (s.phase == OnlinePhase.finished) {
      final endedEarly = s.view?.endedEarly ?? false;
      if (endedEarly && !_showResults) {
        return _EndedDialog(
          state: s,
          onResults: () => setState(() => _showResults = true),
          onHome: _home,
        );
      }
      return const OnlineResultScreen();
    }
    if (s.phase == OnlinePhase.failed) {
      return Scaffold(
        backgroundColor: AppColors.navy,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  s.failure ?? 'Something went wrong.',
                  textAlign: TextAlign.center,
                  style: AppText.onDark,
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
      return const Scaffold(backgroundColor: AppColors.navy);
    }

    final size = MediaQuery.sizeOf(context);
    final panelHeight = min(size.height * 0.52, 470.0);
    final opp = s.opponent;
    final oppAvatar = opp == null ? '🐸' : AvatarPicker.byId(opp.avatarId).emoji;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        backgroundColor: AppColors.navy,
        body: SafeArea(
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  children: [
                    _TopBar(
                      connected: s.connected,
                      clock: _clock(s.remaining),
                      onLeave: _confirmLeave,
                    ),
                    const SizedBox(height: 10),
                    if (s.opponentLost) ...[
                      _LostBanner(
                        name: opp?.name ?? 'Your friend',
                        secondsLeft: ((s.whistleInMs ?? 0) / 1000).ceil(),
                      ),
                      const SizedBox(height: 8),
                    ],
                    _OpponentCard(
                      name: opp?.name ?? 'Friend',
                      avatar: oppAvatar,
                      score: s.opponentPoints,
                      status: s.opponentLost ? 'Connection lost' : 'Playing',
                      pulled: _toast != null,
                    ),
                    Expanded(
                      child: Stack(
                        children: [
                          Positioned.fill(child: GameWidget(game: _game)),
                          if (_toast != null)
                            Positioned(
                              bottom: 8,
                              left: 0,
                              right: 0,
                              child: Center(child: _Toast(text: _toast!)),
                            ),
                        ],
                      ),
                    ),
                    SizedBox(height: panelHeight, child: const OnlineAnswerPanel()),
                  ],
                ),
              ),
              if (!s.connected) _ReconnectOverlay(onLeave: _confirmLeave),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final bool connected;
  final String clock;
  final VoidCallback onLeave;

  const _TopBar({
    required this.connected,
    required this.clock,
    required this.onLeave,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        GestureDetector(
          onTap: onLeave,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.wrong,
              borderRadius: BorderRadius.circular(30),
            ),
            child: Text('Leave', style: AppText.chip.copyWith(color: Colors.white)),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(30),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: connected ? AppColors.green : AppColors.orange,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                connected ? 'Connected' : 'Reconnecting...',
                style: AppText.chip.copyWith(color: Colors.white),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
          ),
          child: Text(clock, style: AppText.clock.copyWith(fontSize: 18)),
        ),
      ],
    );
  }
}

class _OpponentCard extends StatelessWidget {
  final String name;
  final String avatar;
  final int score;
  final String status;
  final bool pulled;

  const _OpponentCard({
    required this.name,
    required this.avatar,
    required this.score,
    required this.status,
    required this.pulled,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.violet, width: 3),
      ),
      child: Column(
        children: [
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: AppColors.violet,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(17)),
            ),
            child: Row(
              children: [
                Text(avatar, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.cardHeader,
                  ),
                ),
                if (pulled) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text('+1 pull', style: AppText.chip),
                  ),
                  const SizedBox(width: 10),
                ],
                Text('$score', style: AppText.cardHeader),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(status, style: AppText.body.copyWith(fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

class _Toast extends StatelessWidget {
  final String text;
  const _Toast({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.violet,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(text, style: AppText.chip.copyWith(color: Colors.white)),
    );
  }
}

class _LostBanner extends StatelessWidget {
  final String name;
  final int secondsLeft;
  const _LostBanner({required this.name, required this.secondsLeft});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.orange,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        "$name's connection was lost. The match ends in ${secondsLeft}s "
        "if they don't come back.",
        textAlign: TextAlign.center,
        style: AppText.chip.copyWith(color: Colors.white),
      ),
    );
  }
}

class _ReconnectOverlay extends StatelessWidget {
  final VoidCallback onLeave;
  const _ReconnectOverlay({required this.onLeave});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Container(
        color: AppColors.navy.withValues(alpha: 0.93),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        alignment: Alignment.center,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.orange, width: 3),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 36,
                height: 36,
                child: CircularProgressIndicator(strokeWidth: 4),
              ),
              const SizedBox(height: 16),
              const Text('Reconnecting...', style: AppText.label),
              const SizedBox(height: 8),
              Text(
                'The clock keeps running. If we can\'t reconnect in 45 '
                'seconds, the match ends and the scores so far decide it.',
                textAlign: TextAlign.center,
                style: AppText.body.copyWith(fontSize: 14),
              ),
              const SizedBox(height: 20),
              SecondaryButton(label: 'Leave match', onPressed: onLeave),
            ],
          ),
        ),
      ),
    );
  }
}

/// Frame 40: the match was ended early because a connection was lost.
class _EndedDialog extends StatelessWidget {
  final OnlineMatchState state;
  final VoidCallback onResults;
  final Future<void> Function() onHome;

  const _EndedDialog({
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

    return Scaffold(
      backgroundColor: AppColors.navy,
      body: Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (avatar != null)
                Container(
                  width: 84,
                  height: 84,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: avatar.color,
                    shape: BoxShape.circle,
                  ),
                  child: Text(avatar.emoji, style: const TextStyle(fontSize: 40)),
                ),
              const SizedBox(height: 16),
              Text(title, textAlign: TextAlign.center, style: AppText.label),
              const SizedBox(height: 20),
              PrimaryButton(label: 'See results', onPressed: onResults),
              const SizedBox(height: 12),
              SecondaryButton(label: 'Back to home', onPressed: onHome),
            ],
          ),
        ),
      ),
    );
  }
}