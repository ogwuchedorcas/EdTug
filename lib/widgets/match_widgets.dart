import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';

import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text.dart';
import 'answer_widgets.dart';

/// Pieces shared by the local / vs Tugsy match and the online match
/// (frames 19-26 and 37-40).

Widget tugsyAvatar() =>
    SvgPicture.asset('assets/images/tugsy.svg', width: 33.6, height: 30.24);

/// A soft lighter circle behind the action (the frames' "Spotlight").
class Spotlight extends StatelessWidget {
  final double size;
  final double top;
  final double? left; // null = centred
  const Spotlight({super.key, required this.size, required this.top, this.left});

  @override
  Widget build(BuildContext context) {
    final circle = IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [AppColors.gameBgLight, AppColors.gameBg.withAlpha(0)],
          ),
        ),
      ),
    );
    if (left != null) {
      return Positioned(top: top, left: left, child: circle);
    }
    return Positioned(
      top: top,
      left: 0,
      right: 0,
      child: Center(child: circle),
    );
  }
}

/// The translucent pill buttons on the dark match screens ("End tug",
/// "Leave").
class GamePillButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const GamePillButton({super.key, this.label = 'End tug', required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.gameBgLight,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: SizedBox(
          height: 36,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(child: Text(label, style: AppText.labelInverse)),
          ),
        ),
      ),
    );
  }
}

/// v3 "Timer": dark pill with a clock icon and the time left.
class TimerPill extends StatelessWidget {
  final Duration remaining;
  const TimerPill({super.key, required this.remaining});

  /// 75 seconds -> "1:15"
  static String _clock(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const ShapeDecoration(
        color: AppColors.surfaceInverse,
        shape: StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.timer_outlined,
            size: 18,
            color: AppColors.textInverse,
          ),
          const SizedBox(width: 6),
          Text(_clock(remaining), style: AppText.labelInverse),
        ],
      ),
    );
  }
}

/// The green "Dokie pulls! +1" pill under the rope. Keeps its space when
/// hidden so nothing jumps.
class PullToast extends StatelessWidget {
  final String? text;
  const PullToast({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final label = text;
    return SizedBox(
      height: 36,
      child: label == null
          ? null
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              alignment: Alignment.center,
              decoration: const ShapeDecoration(
                color: AppColors.success,
                shape: StadiumBorder(),
              ),
              child: Text(
                label,
                style: AppText.bodyStrong.copyWith(
                  color: AppColors.textInverse,
                ),
              ),
            ),
    );
  }
}

/// The coloured pill at the top of a card: avatar, name, "+1 pull", score.
class PlayerTag extends StatelessWidget {
  final Color color;
  final Color softColor;
  final Widget avatar;
  final String name;
  final int score;
  final bool plusOne;

  const PlayerTag({super.key, 
    required this.color,
    required this.softColor,
    required this.avatar,
    required this.name,
    required this.score,
    this.plusOne = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
      decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: softColor, shape: BoxShape.circle),
            child: avatar,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.bodyStrong.copyWith(color: AppColors.textInverse),
            ),
          ),
          if (plusOne) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: const ShapeDecoration(
                color: AppColors.surface,
                shape: StadiumBorder(),
              ),
              child: Text(
                '+1 pull',
                style: AppText.caption.copyWith(color: color),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Text('$score', style: AppText.headingInverse),
        ],
      ),
    );
  }
}

/// "Question is private" + "Thinking…": Tugsy's question is never shown.
class PrivateStatus extends StatelessWidget {
  final bool stacked; // true = one above the other (landscape panel)
  final String status; // "Thinking…", "Playing", "Connection lost"
  final Color statusColor;
  final Color statusBackground;
  const PrivateStatus({
    super.key,
    this.stacked = false,
    this.status = 'Thinking…',
    this.statusColor = AppColors.playerTwo,
    this.statusBackground = AppColors.playerTwoSoft,
  });

  @override
  Widget build(BuildContext context) {
    final private = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.lock_outline_rounded,
            size: 16,
            color: AppColors.textSecondary,
          ),
          SizedBox(width: 8),
          Flexible(
            child: Text(
              'Question is private',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption,
            ),
          ),
        ],
      ),
    );
    final thinking = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      alignment: Alignment.center,
      decoration: ShapeDecoration(
        color: statusBackground,
        shape: const StadiumBorder(),
      ),
      child: Text(
        status,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppText.caption.copyWith(color: statusColor),
      ),
    );

    if (stacked) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [private, const SizedBox(height: 8), thinking],
      );
    }
    return Row(
      children: [
        Expanded(child: private),
        const SizedBox(width: 8),
        Expanded(child: thinking),
      ],
    );
  }
}

/// v3 "Question card": pale, rounded, with a coloured strip on the left.
/// (Flutter can't round a border that's only on one side, so the strip is
/// drawn as its own bar inside a rounded clip.)
class QuestionCard extends StatelessWidget {
  final String text;
  final TextStyle style;
  final Color color;
  final double maxHeight;

  const QuestionCard({super.key, 
    required this.text,
    required this.style,
    required this.color,
    required this.maxHeight,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Stack(
        children: [
          Container(
            width: double.infinity,
            constraints: BoxConstraints(maxHeight: maxHeight),
            color: AppColors.surfaceSubtle,
            padding: const EdgeInsets.fromLTRB(17, 10, 12, 10),
            child: FitText(
              text: text,
              style: style,
              alignment: Alignment.centerLeft,
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 5,
            child: ColoredBox(color: color),
          ),
        ],
      ),
    );
  }
}

/// Frame 22: the 3-2-1-Go over the match. Each number pops in; the overlay
/// also blocks taps until play starts.
class CountdownOverlay extends StatelessWidget {
  final int value; // 3, 2, 1, then 0 for "Go!"
  final String hint;

  const CountdownOverlay({super.key, required this.value, required this.hint});

  @override
  Widget build(BuildContext context) {
    final go = value <= 0;
    return Positioned.fill(
      // Sits outside the layout's Scaffold, so it needs its own Material
      // for text to render without the debug underline.
      child: Material(
        type: MaterialType.transparency,
        child: AbsorbPointer(
        child: ColoredBox(
          color: const Color(0xB8000000), // v3 overlay, black at 72%
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 140,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 350),
                      switchInCurve: Curves.easeOutBack,
                      switchOutCurve: Curves.easeIn,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(
                          scale: Tween(begin: 0.4, end: 1.0).animate(animation),
                          child: child,
                        ),
                      ),
                      child: Text(
                        go ? 'Go!' : '$value',
                        key: ValueKey(value),
                        style: AppText.display.copyWith(
                          fontSize: 120,
                          height: 1.15,
                          color: go ? AppColors.grass : AppColors.accent,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    hint,
                    textAlign: TextAlign.center,
                    style: AppText.subheadingInverse,
                  ),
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
