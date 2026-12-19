import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class AvatarOption {
  final String emoji;
  final String id;
  final Color color;
  const AvatarOption(this.emoji, this.id, this.color);
}

class AvatarPicker extends StatelessWidget {
  static const options = [
    AvatarOption('🦊', 'fox', Color(0xFFFFE3BC)),
    AvatarOption('🦁', 'lion', Color(0xFFFFE3BC)),
    AvatarOption('🐸', 'frog', Color(0xFFFFD9E0)),
    AvatarOption('🐼', 'panda', Color(0xFFFFD9E0)),
    AvatarOption('🐙', 'octopus', Color(0xFFE3DFFF)),
    AvatarOption('🦉', 'owl', Color(0xFFD8F0E4)),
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
    this.size = 62,
    this.spacing = 20,
    this.runSpacing = 12,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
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
                // Always 3px wide, so selecting doesn't shift the layout.
                border: Border.all(
                  color: i == selectedIndex
                      ? AppColors.orange
                      : Colors.transparent,
                  width: 3,
                ),
              ),
              child: Text(
                options[i].emoji,
                style: const TextStyle(fontSize: 30),
              ),
            ),
          ),
      ],
    );
  }

  /// The circle colour for an avatar emoji (mint for anything not in the list,
  /// such as the AI robot).
  static Color colorFor(String emoji) {
    for (final o in options) {
      if (o.emoji == emoji) return o.color;
    }
    return const Color(0xFFD8F0E4);
  }
}
