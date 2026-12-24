import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text.dart';

/// A smooth match-length slider from [min] to [max] (1:00 to 5:00 for local
/// and vs Tugsy matches; online passes 0:30 to 10:00). Dragging is continuous; the value it reports is
/// rounded to the nearest 5 seconds so the clock starts on a tidy number.
class MatchLengthSlider extends StatelessWidget {
  static const _stepSeconds = 5;

  final Duration min;
  final Duration max;
  final Duration value;
  final ValueChanged<Duration> onChanged;
  final String title;
  final TextStyle titleStyle;

  const MatchLengthSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.title = 'Match length',
    this.titleStyle = AppText.label,
    this.min = const Duration(minutes: 1),
    this.max = const Duration(minutes: 5),
  });

  /// 150 seconds -> "2:30"
  static String format(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final seconds = value.inSeconds
        .clamp(min.inSeconds, max.inSeconds)
        .toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(title, style: titleStyle)),
            // The current length in a yellow pill.
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.sun,
                borderRadius: BorderRadius.circular(AppRadius.full),
                border: Border.all(color: AppColors.borderStrong, width: 2),
              ),
              child: Text(format(value), style: AppText.label),
            ),
          ],
        ),
        const SizedBox(height: 4),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 12,
            activeTrackColor: AppColors.sun,
            inactiveTrackColor: AppColors.canvasAlt,
            overlayColor: AppColors.sun.withAlpha(60),
            thumbColor: AppColors.sun,
            thumbShape: const RoundSliderThumbShape(
              enabledThumbRadius: 13,
              elevation: 0,
              pressedElevation: 0,
            ),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 22),
            trackShape: const RoundedRectSliderTrackShape(),
          ),
          child: Slider(
            value: seconds,
            min: min.inSeconds.toDouble(),
            max: max.inSeconds.toDouble(),
            // No divisions: the thumb moves smoothly.
            onChanged: (v) {
              final rounded = (v / _stepSeconds).round() * _stepSeconds;
              onChanged(Duration(seconds: rounded));
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(format(min), style: AppText.caption),
              Text(format(max), style: AppText.caption),
            ],
          ),
        ),
      ],
    );
  }
}
