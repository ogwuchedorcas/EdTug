import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_motion.dart';

/// v3 "Toggle": a pill with a white knob, green when on. Only the picture:
/// the row it sits in handles the taps.
class ChunkySwitch extends StatelessWidget {
  final bool on;
  const ChunkySwitch({super.key, required this.on});

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.reduced(context)
        ? Duration.zero
        : AppMotion.fast;
    return AnimatedContainer(
      duration: duration,
      width: 56,
      height: 34,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: on ? AppColors.grass : AppColors.canvasAlt,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: AppColors.borderStrong, width: 2),
      ),
      child: AnimatedAlign(
        duration: duration,
        curve: AppMotion.enter,
        alignment: on ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: AppColors.surface,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.borderStrong, width: 2),
          ),
        ),
      ),
    );
  }
}
