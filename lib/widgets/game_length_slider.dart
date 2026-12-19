import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// The game-length slider. It owns no state: the screen keeps the chosen
/// index and passes it in, so every setup screen can reuse this.
class GameLengthSlider extends StatelessWidget {
  static const options = [
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 2),
    Duration(minutes: 3),
    Duration(minutes: 5),
    Duration(minutes: 7),
    Duration(minutes: 10),
  ];

  /// 90 seconds -> "1:30"
  static String format(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  final int index;
  final ValueChanged<int> onChanged;

  const GameLengthSlider({
    super.key,
    required this.index,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final last = options.length - 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Game Length', style: AppText.label),
            Container(
              height: 25,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.ink,
                borderRadius: BorderRadius.circular(30),
              ),
              child: Text(format(options[index]), style: AppText.chip),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 9,
            activeTrackColor: AppColors.ink,
            inactiveTrackColor: AppColors.slate,
            thumbColor: AppColors.ink,
            overlayColor: AppColors.ink.withAlpha(30),
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8.5),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
            tickMarkShape: SliderTickMarkShape.noTickMark,
          ),
          child: Slider(
            value: index.toDouble(),
            min: 0,
            max: last.toDouble(),
            divisions: last,
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(format(options.first), style: AppText.body),
              Text(format(options.last), style: AppText.body),
            ],
          ),
        ),
      ],
    );
  }
}