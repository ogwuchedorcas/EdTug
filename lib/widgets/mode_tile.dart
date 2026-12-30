import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'tugsy_rive.dart';

/// v3 mode tile ("With a friend" / "vs Tugsy" / "Online"): a coloured block
/// with a big emoji (or Tugsy's picture) over a label, dark outline
/// and chunky shadow.
class ModeTile extends StatelessWidget {
  final String emoji;
  final Widget? icon; // shown instead of the emoji when set
  final String label;
  final Color color;
  final Color textColor;
  final VoidCallback onTap;
  final double? height; // null = as tall as its content

  /// No shadow or margin: used inside an OpenContainer, which draws the
  /// shadow itself so the tile can grow into the next page.
  final bool flat;

  const ModeTile({
    super.key,
    required this.emoji,
    required this.label,
    required this.color,
    required this.onTap,
    this.textColor = AppColors.textInverse,
    this.height,
    this.icon,
    this.flat = false,
  });

  /// The three modes in their v3 colours.
  static ModeTile friend({
    required VoidCallback onTap,
    double? height,
    bool flat = false,
  }) => ModeTile(
    emoji: '👫',
    label: 'With a friend',
    color: AppColors.playerOne,
    onTap: onTap,
    height: height,
    flat: flat,
  );

  static ModeTile tugsy({
    required VoidCallback onTap,
    double? height,
    bool flat = false,
  }) => ModeTile(
    emoji: '🐘',
    // Tugsy's picture. On the Mode screen he flies into the vs Tugsy setup
    // (same Hero tag there), where the animated Tugsy takes over.
    icon: TugsyHero(
      tag: TugsyRive.heroVs,
      child: Image.asset(
        'assets/images/tugsy_icon.png',
        width: 40,
        height: 38,
        excludeFromSemantics: true, // the label says it
      ),
    ),
    label: 'vs Tugsy',
    color: AppColors.playerTwo,
    onTap: onTap,
    height: height,
    flat: flat,
  );

  static ModeTile online({
    required VoidCallback onTap,
    double? height,
    bool flat = false,
  }) => ModeTile(
    emoji: '🌐',
    label: 'Online',
    color: AppColors.grass,
    textColor: AppColors.textPrimary,
    onTap: onTap,
    height: height,
    flat: flat,
  );

  static const radius = 20.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      margin: flat ? null : const EdgeInsets.only(bottom: 4), // shadow room
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.borderStrong, width: 3),
        boxShadow: flat
            ? null
            : const [
                BoxShadow(color: AppColors.borderStrong, offset: Offset(0, 4)),
              ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                icon ??
                    Text(
                      emoji,
                      style: const TextStyle(fontSize: 32, height: 1.2),
                    ),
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
