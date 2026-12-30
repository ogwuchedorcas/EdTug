import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class AvatarOption {
  final String emoji;
  final String id;
  final Color color;
  const AvatarOption(this.emoji, this.id, this.color);
}

/// v3 "Avatar" picker: emoji in soft coloured circles; the chosen one gets a
/// thick navy ring.
class AvatarPicker extends StatelessWidget {
  // Order and colours follow frame 03 Player setup. Profiles store the id,
  // so changing the order never changes anyone's avatar.
  static const options = [
    AvatarOption('🦊', 'fox', AppColors.accentSoft),
    AvatarOption('🐸', 'frog', AppColors.successSoft),
    AvatarOption('🐼', 'panda', AppColors.playerTwoSoft),
    AvatarOption('🦉', 'owl', AppColors.warningSoft),
    AvatarOption('🐯', 'tiger', AppColors.accentSoft),
    AvatarOption('🐙', 'octopus', AppColors.playerOneSoft),
    AvatarOption('🦁', 'lion', AppColors.warningSoft),
    AvatarOption('🐨', 'koala', AppColors.playerTwoSoft),
  ];

  /// These will come with Tug+. Until then they only show a padlock.
  static const locked = [
    AvatarOption('🦄', 'unicorn', AppColors.playerTwoSoft),
    AvatarOption('🐲', 'dragon', AppColors.successSoft),
    AvatarOption('🦖', 'dinosaur', AppColors.skySoft),
    AvatarOption('🐧', 'penguin', AppColors.berrySoft),
  ];

  static AvatarOption byId(String id) =>
      options.firstWhere((o) => o.id == id, orElse: () => options.first);

  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final double size;
  final double spacing;
  final double runSpacing;
  final WrapAlignment alignment;

  /// Given: the locked avatars are shown too, and tapping one calls this.
  final VoidCallback? onLockedTap;

  const AvatarPicker({
    super.key,
    required this.selectedIndex,
    required this.onChanged,
    this.size = 64,
    this.spacing = 16,
    this.runSpacing = 16,
    this.alignment = WrapAlignment.center,
    this.onLockedTap,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: alignment,
      spacing: spacing,
      runSpacing: runSpacing,
      children: [
        for (var i = 0; i < options.length; i++)
          GestureDetector(
            onTap: () => onChanged(i),
            child: Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: options[i].color,
                shape: BoxShape.circle,
                // Always 4 px wide (transparent when not chosen), so
                // selecting doesn't shift the layout.
                border: Border.all(
                  color: i == selectedIndex
                      ? AppColors.brandPrimary
                      : Colors.transparent,
                  width: 4,
                ),
              ),
              child: Text(
                options[i].emoji,
                style: TextStyle(fontSize: size / 2),
              ),
            ),
          ),
        if (onLockedTap != null)
          for (final option in locked)
            Semantics(
              button: true,
              label: '${option.id}, comes with Tug+',
              excludeSemantics: true,
              onTap: onLockedTap,
              child: GestureDetector(
                onTap: onLockedTap,
                child: SizedBox.square(
                  dimension: size,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        margin: const EdgeInsets.all(4),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: option.color,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          option.emoji,
                          style: TextStyle(fontSize: size / 2),
                        ),
                      ),
                      const Positioned(top: -2, right: -2, child: LockBadge()),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }

  /// The circle colour for an avatar emoji (mint for anything not in the list,
  /// such as the AI opponent).
  static Color colorFor(String emoji) {
    for (final o in options) {
      if (o.emoji == emoji) return o.color;
    }
    return AppColors.successSoft;
  }
}

/// The small purple padlock on things that come with Tug+.
class LockBadge extends StatelessWidget {
  const LockBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: AppColors.grape,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.surface, width: 2),
      ),
      child: const Icon(
        Icons.lock_rounded,
        size: 13,
        color: AppColors.textInverse,
      ),
    );
  }
}
