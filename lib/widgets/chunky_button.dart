import 'package:flutter/material.dart';

import '../theme/app_text.dart';

/// A rounded button with a solid "raised" edge below it.
/// PrimaryButton and SecondaryButton just choose its colours.
class ChunkyButton extends StatelessWidget {
  final String label;
  final Color color;
  final Color shadowColor;
  final Color textColor;
  final double height;
  final double maxWidth;
  final VoidCallback? onPressed; // null = disabled

  const ChunkyButton({
    super.key,
    required this.label,
    required this.color,
    required this.shadowColor,
    required this.textColor,
    required this.height,
    required this.maxWidth,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Opacity(
          opacity: onPressed == null ? 0.5 : 1,
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(color: shadowColor, offset: const Offset(0, 5)),
              ],
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: onPressed,
                child: Center(
                  child: Text(
                    label,
                    style: AppText.button.copyWith(color: textColor),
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
