import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text.dart';

/// The v3 "Button" component: a rounded block with a thick dark outline and
/// the solid "chunky" shadow under it. PrimaryButton and SecondaryButton just
/// choose its colours. When disabled it switches to the flat Disabled look
/// (pale fill, light outline, grey text, no shadow), as in Figma.
class ChunkyButton extends StatelessWidget {
  final String label;
  final Color color;
  final Color textColor;
  final double height;
  final double maxWidth;
  final VoidCallback? onPressed; // null = disabled

  const ChunkyButton({
    super.key,
    required this.label,
    required this.color,
    required this.textColor,
    required this.height,
    required this.maxWidth,
    this.onPressed,
  });

  static const double _radius = 20; // Figma: 20 on buttons

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Container(
          height: height,
          decoration: BoxDecoration(
            color: enabled ? color : AppColors.canvasAlt,
            borderRadius: BorderRadius.circular(_radius),
            border: Border.all(
              color: enabled ? AppColors.borderStrong : AppColors.borderSubtle,
              width: enabled ? 3 : 2,
            ),
            boxShadow: enabled ? AppShadows.chunky : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(_radius),
              onTap: onPressed,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    label,
                    style: AppText.button.copyWith(
                      color: enabled ? textColor : AppColors.textDisabled,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
