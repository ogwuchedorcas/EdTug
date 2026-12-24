import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'chunky_button.dart';

/// v3 Button, Secondary variant: white with navy text.
class SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed; // null = disabled
  final double height;
  final double maxWidth;

  const SecondaryButton({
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
      color: AppColors.surface,
      textColor: AppColors.textPrimary,
      height: height,
      maxWidth: maxWidth,
      onPressed: onPressed,
    );
  }
}
