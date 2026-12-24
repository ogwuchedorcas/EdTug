import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// v3 "Rope Meter": a red/blue bar with tick marks and a marker that moves
/// one tick toward a player for every point they're ahead.
///
/// [lead] = player one's score minus player two's. Player one is on the
/// LEFT, so a positive lead moves the marker left.
class RopeMeter extends StatelessWidget {
  final int lead;
  const RopeMeter({super.key, required this.lead});

  static const int _ticksEachSide = 2;
  static const int _maxSteps = 3; // the marker stops at 3 ticks out
  static const double _height = 36;
  static const double _bar = 14;
  static const double _marker = 28;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _height,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          final step = (w / 2 - _marker / 2) / _maxSteps;
          final steps = lead.clamp(-_maxSteps, _maxSteps);
          final markerX = w / 2 - steps * step;

          return Stack(
            clipBehavior: Clip.none,
            children: [
              // The bar: red half (player one) and blue half (player two).
              Positioned(
                left: 0,
                right: 0,
                top: (_height - _bar) / 2,
                height: _bar,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(_bar / 2),
                  child: const Row(
                    children: [
                      Expanded(child: ColoredBox(color: AppColors.playerOne)),
                      Expanded(child: ColoredBox(color: AppColors.playerTwo)),
                    ],
                  ),
                ),
              ),
              // Ticks: one per point, the centre one a little thicker.
              for (var i = -_ticksEachSide; i <= _ticksEachSide; i++)
                Positioned(
                  left: w / 2 + i * step - (i == 0 ? 2 : 1.5),
                  top: (_height - 22) / 2,
                  width: i == 0 ? 4 : 3,
                  height: 22,
                  child: const ColoredBox(color: AppColors.textInverse),
                ),
              // The marker slides (with a little bounce) when the lead changes.
              AnimatedPositioned(
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutBack,
                left: markerX - _marker / 2,
                top: (_height - _marker) / 2,
                width: _marker,
                height: _marker,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.borderStrong, width: 3),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
