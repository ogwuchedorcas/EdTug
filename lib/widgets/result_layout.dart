import 'package:flutter/material.dart';

import '../theme/app_background.dart';
import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_motion.dart';
import '../theme/app_text.dart';
import 'entrance.dart';
import 'primary_button.dart';
import 'rotating_sunburst.dart';

enum ResultKind { won, lost, draw }

/// One side of the "8 vs 5" row.
class ResultSide {
  final Widget avatar; // emoji Text or Tugsy's picture
  final Color avatarColor; // the soft circle behind it
  final String name;
  final int score;

  const ResultSide({
    required this.avatar,
    required this.avatarColor,
    required this.name,
    required this.score,
  });
}

/// One stat in the white stats card ("80%" over "Accuracy").
typedef ResultStat = (String value, String label);

/// Frames 27-29: the shared result layout, used by the local / vs Tugsy
/// Game Over screen (and meant for the online result screen too).
class ResultLayout extends StatelessWidget {
  final ResultKind kind;
  final String title;
  final String subtitle;
  final ResultSide left;
  final ResultSide right;

  /// Which side won (true = left, false = right, null = draw). The winner
  /// gets the orange ring and the darker score.
  final bool? leftWon;

  /// Stats cards; each has an optional heading (a player's name in local
  /// matches) and three stats.
  final List<(String?, List<ResultStat>)> statCards;
  final String? primaryLabel; // e.g. "Tug again"; null = no button
  final VoidCallback? onPrimary;
  final String? message; // a line under the scores, e.g. about the friend
  final VoidCallback onHome;
  final Widget? note; // e.g. "ended early" line under the scores
  final Widget? hero; // e.g. animated Tugsy above the result tag

  const ResultLayout({
    super.key,
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.left,
    required this.right,
    required this.leftWon,
    required this.statCards,
    required this.onHome,
    this.primaryLabel,
    this.onPrimary,
    this.message,
    this.note,
    this.hero,
  });

  @override
  Widget build(BuildContext context) {
    // Game over always celebrates: the app's own "Reduce motion" switch
    // doesn't count here, only the phone's accessibility setting.
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        disableAnimations: View.of(context)
            .platformDispatcher
            .accessibilityFeatures
            .disableAnimations,
      ),
      child: _page(context),
    );
  }

  Widget _page(BuildContext context) {
    final maxWidth = AppLayout.menuMaxWidth(context);
    // Marks Tugsy's place, so the sunburst can shine from behind him.
    final tugsySpot = GlobalObjectKey(context);

    return Scaffold(
      body: AppBackground(
        // The Welcome background without its rays; the rays turn slowly
        // underneath instead.
        backdrop: AppBackdrop.celebrate,
        underlay: RotatingSunburst(centreOn: hero == null ? null : tugsySpot),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            // The result arrives in order over about a
                            // second: tag pops, title, subtitle, Tugsy,
                            // then the scores count up and the stats rise.
                            const SizedBox(height: 44),
                            Entrance.pop(child: _ResultTag(kind: kind)),
                            const SizedBox(height: 20),
                            Entrance(
                              delay: const Duration(milliseconds: 100),
                              from: Offset.zero,
                              scaleFrom: 0.85,
                              curve: AppMotion.pop,
                              child: Text(
                                title,
                                textAlign: TextAlign.center,
                                style: AppText.display,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Entrance(
                              delay: const Duration(milliseconds: 180),
                              child: Text(
                                subtitle,
                                textAlign: TextAlign.center,
                                style: AppText.bodyMuted,
                              ),
                            ),
                            // v3 frames 27-29: the big Tugsy sits under the
                            // subtitle, and the score row has no avatars.
                            if (hero != null) ...[
                              const SizedBox(height: 20),
                              Entrance(
                                key: tugsySpot,
                                delay: const Duration(milliseconds: 260),
                                from: const Offset(0, 0.08),
                                child: hero!,
                              ),
                            ],
                            const SizedBox(height: 20),
                            const Entrance(
                              delay: Duration(milliseconds: 380),
                              child: Text(
                                'Correct answers',
                                style: AppText.caption,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Flexible(
                                  child: _Side(
                                    side: left,
                                    dim: leftWon == false,
                                  ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.fromLTRB(24, 12, 24, 0),
                                  child: Text(
                                    'vs',
                                    style: TextStyle(
                                      fontFamily: AppText.fontFamily,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                Flexible(
                                  child: _Side(
                                    side: right,
                                    dim: leftWon == true,
                                  ),
                                ),
                              ],
                            ),
                            // Up here, so the buttons below never move.
                            if (message != null) ...[
                              const SizedBox(height: 12),
                              Semantics(
                                liveRegion: true, // read out when it changes
                                child: Text(
                                  message!,
                                  textAlign: TextAlign.center,
                                  style: AppText.bodyStrong,
                                ),
                              ),
                            ],
                            if (note != null) ...[
                              const SizedBox(height: 8),
                              note!,
                            ],
                            for (final (i, (heading, stats))
                                in statCards.indexed) ...[
                              const SizedBox(height: 20),
                              Entrance(
                                delay: Duration(milliseconds: 700 + 80 * i),
                                child: _StatsCard(
                                  heading: heading,
                                  stats: stats,
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                          ],
                        ),
                      ),
                    ),
                    if (primaryLabel != null) ...[
                      PrimaryButton(
                        label: primaryLabel!,
                        onPressed: onPrimary,
                        maxWidth: double.infinity,
                      ),
                      const SizedBox(height: 16),
                    ],
                    TextButton(
                      onPressed: onHome,
                      child: Text(
                        'Back to home',
                        style: AppText.bodyStrong.copyWith(
                          color: AppColors.brandPrimary,
                          decoration: TextDecoration.underline,
                          decorationColor: AppColors.brandPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "🏆 Victory" (green) / "Good effort" (blue) / "Tie" (dark).
class _ResultTag extends StatelessWidget {
  final ResultKind kind;
  const _ResultTag({required this.kind});

  @override
  Widget build(BuildContext context) {
    final (String text, Color color) = switch (kind) {
      ResultKind.won => ('🏆 Victory', AppColors.success),
      ResultKind.lost => ('Good effort', AppColors.playerTwo),
      ResultKind.draw => ('Tie', AppColors.surfaceInverse),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
      child: Text(text, style: AppText.labelInverse),
    );
  }
}

/// One side of the score row: the score over the name. (v3 dropped the
/// avatar circles here, so ResultSide.avatar and .avatarColor aren't shown.)
class _Side extends StatelessWidget {
  final ResultSide side;
  final bool dim; // the loser's score is lighter
  const _Side({required this.side, required this.dim});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Counts up from 0 once the scores row has arrived.
        CountUp(
          value: side.score,
          delay: const Duration(milliseconds: 420),
          style: AppText.score.copyWith(
            color: dim ? AppColors.textSecondary : AppColors.textPrimary,
          ),
        ),
        Text(
          side.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.label.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _StatsCard extends StatelessWidget {
  final String? heading;
  final List<ResultStat> stats;
  const _StatsCard({required this.heading, required this.stats});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.borderSubtle, width: 2),
      ),
      child: Column(
        children: [
          if (heading != null) ...[
            Text(heading!, style: AppText.label),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              for (final (value, label) in stats)
                Expanded(
                  child: Column(
                    children: [
                      Text(value, style: AppText.heading),
                      const SizedBox(height: 2),
                      Text(label, style: AppText.caption),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
