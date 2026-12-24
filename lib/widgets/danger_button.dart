import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'chunky_button.dart';

/// v3 Button, Danger variant: for destructive actions only (end, leave,
/// delete).
class DangerButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed; // null = disabled
  final double height;
  final double maxWidth;

  const DangerButton({
    super.key,
    required this.label,
    this.onPressed,
    this.height = 56,
    this.maxWidth = 340,
  });

  @override
  Widget build(BuildContext context) {
    return ChunkyButton(
      label: label,
      color: AppColors.error,
      textColor: AppColors.textInverse,
      height: height,
      maxWidth: maxWidth,
      onPressed: onPressed,
    );
  }
}
