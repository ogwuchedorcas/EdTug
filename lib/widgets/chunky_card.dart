import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text.dart';

/// The v3 card used across Profile: dark outline, chunky shadow, corners of 20.
class ChunkyCard extends StatelessWidget {
  static const double radius = 20;

  final Widget child;
  final Color color;
  final EdgeInsets padding;

  const ChunkyCard({
    super.key,
    required this.child,
    this.color = AppColors.surface,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 4), // room for the shadow
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.borderStrong, width: 2),
        boxShadow: AppShadows.chunky,
      ),
      child: child,
    );
  }
}

/// A small outlined label, such as "Age 7–11" or "Free plan". Not tappable.
class AppPill extends StatelessWidget {
  final String label;
  final Color color;
  const AppPill({
    super.key,
    required this.label,
    this.color = AppColors.surface,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(color: AppColors.borderStrong, width: 2),
      ),
      child: Text(
        label,
        style: AppText.caption.copyWith(color: AppColors.textPrimary),
      ),
    );
  }
}

/// The empty track of a progress bar, with [fraction] (0 to 1) filled in.
class ChunkyBar extends StatelessWidget {
  final double fraction;
  final Color color;
  final double height;
  const ChunkyBar({
    super.key,
    required this.fraction,
    this.color = AppColors.grass,
    this.height = 14,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.canvasAlt,
        borderRadius: BorderRadius.circular(6),
      ),
      // In front, so the filled part never covers the outline.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.borderStrong, width: 2),
      ),
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: fraction.clamp(0.0, 1.0),
        heightFactor: 1,
        child: ColoredBox(color: color),
      ),
    );
  }
}
