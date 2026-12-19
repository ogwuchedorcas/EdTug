import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'chunky_button.dart';

class SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed; // null = disabled
  final double height;
  final double maxWidth;

  const SecondaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.height = 50,
    this.maxWidth = 340,
  });

  @override
  Widget build(BuildContext context) {
    return ChunkyButton(
      label: label,
      color: AppColors.peach,
      shadowColor: AppColors.peachShadow,
      textColor: AppColors.navy,
      height: height,
      maxWidth: maxWidth,
      onPressed: onPressed,
    );
  }
}
