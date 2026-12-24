import 'package:flutter/material.dart';

import '../theme/app_background.dart';
import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text.dart';
import 'primary_button.dart';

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
  final VoidCallback onHome;
  final Widget? note; // e.g. "ended early" line under the scores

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
    this.note,
  });

  @override
  Widget build(BuildContext context) {
    final maxWidth = AppLayout.menuMaxWidth(context);

    return Scaffold(
      body: AppBackground(
        backdrop: AppBackdrop.welcome,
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
                            const SizedBox(height: 44),
                            _ResultTag(kind: kind),
                            const SizedBox(height: 20),
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: AppText.display,
                            ),
                            const SizedBox(height: 20),
                            Text(
                              subtitle,
                              textAlign: TextAlign.center,
                              style: AppText.bodyMuted,
                            ),
                            const SizedBox(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: _Side(
                                    side: left,
                                    winner: leftWon == true,
                                    dim: leftWon == false,
                                  ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.only(top: 38),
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
                                Expanded(
                                  child: _Side(
                                    side: right,
                                    winner: leftWon == false,
                                    dim: leftWon == true,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            const Text(
                              'Correct answers',
                              style: AppText.caption,
                            ),
                            if (note != null) ...[
                              const SizedBox(height: 8),
                              note!,
                            ],
                            for (final (heading, stats) in statCards) ...[
                              const SizedBox(height: 20),
                              _StatsCard(heading: heading, stats: stats),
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

class _Side extends StatelessWidget {
  final ResultSide side;
  final bool winner;
  final bool dim; // the loser's score is lighter
  const _Side({required this.side, required this.winner, required this.dim});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 96,
          height: 96,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: winner ? AppColors.accentSoft : side.avatarColor,
            shape: BoxShape.circle,
            border: winner
                ? Border.all(color: AppColors.accent, width: 4)
                : null,
          ),
          child: side.avatar,
        ),
        const SizedBox(height: 6),
        Text(
          '${side.score}',
          style: AppText.score.copyWith(
            color: dim ? AppColors.textSecondary : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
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
