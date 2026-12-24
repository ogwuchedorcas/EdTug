import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// v3 mode tile ("With a friend" / "vs Tugsy" / "Online"): a coloured block
/// with a big emoji over a label, dark outline and chunky shadow.
class ModeTile extends StatelessWidget {
  final String emoji;
  final String label;
  final Color color;
  final Color textColor;
  final VoidCallback onTap;
  final double? height; // null = as tall as its content

  const ModeTile({
    super.key,
    required this.emoji,
    required this.label,
    required this.color,
    required this.onTap,
    this.textColor = AppColors.textInverse,
    this.height,
  });

  /// The three modes in their v3 colours.
  static ModeTile friend({required VoidCallback onTap, double? height}) =>
      ModeTile(
        emoji: '👫',
        label: 'With a friend',
        color: AppColors.playerOne,
        onTap: onTap,
        height: height,
      );

  static ModeTile tugsy({required VoidCallback onTap, double? height}) =>
      ModeTile(
        emoji: '🐘',
        label: 'vs Tugsy',
        color: AppColors.playerTwo,
        onTap: onTap,
        height: height,
      );

  static ModeTile online({required VoidCallback onTap, double? height}) =>
      ModeTile(
        emoji: '🌐',
        label: 'Online',
        color: AppColors.grass,
        textColor: AppColors.textPrimary,
        onTap: onTap,
        height: height,
      );

  static const _radius = 20.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      margin: const EdgeInsets.only(bottom: 4), // room for the shadow
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(_radius),
        border: Border.all(color: AppColors.borderStrong, width: 3),
        boxShadow: const [
          BoxShadow(color: AppColors.borderStrong, offset: Offset(0, 4)),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(_radius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(emoji, style: const TextStyle(fontSize: 32, height: 1.2)),
                const SizedBox(height: 6),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.label.copyWith(color: textColor),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
