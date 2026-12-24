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

  static AvatarOption byId(String id) =>
      options.firstWhere((o) => o.id == id, orElse: () => options.first);

  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final double size;
  final double spacing;
  final double runSpacing;

  const AvatarPicker({
    super.key,
    required this.selectedIndex,
    required this.onChanged,
    this.size = 64,
    this.spacing = 16,
    this.runSpacing = 16,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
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
