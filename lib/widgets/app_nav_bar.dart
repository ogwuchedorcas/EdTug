import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import '../theme/app_text.dart';

/// v3 "Nav Bar": Home / Study / Profile. The current tab sits on a yellow
/// pill with a dark outline; the pill slides to the tab you tap.
///
/// Each tab gets an equal slot, so the pill's position is simply
/// "slot number x slot width". Only the pill moves, on its own layer.
class AppNavBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;

  const AppNavBar({super.key, required this.index, required this.onTap});

  static const _tabs = [
    (Icons.home_outlined, 'Home'),
    (Icons.book_outlined, 'Study'),
    (Icons.person_outline_rounded, 'Profile'),
  ];

  static const _pillWidth = 96.0;
  static const _height = 56.0;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.reduced(context)
        ? Duration.zero
        : AppMotion.slide;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.borderSubtle, width: 2),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: SizedBox(
            height: _height,
            child: LayoutBuilder(
              builder: (context, box) {
                final slot = box.maxWidth / _tabs.length;
                return Stack(
                  children: [
                    // The yellow pill, behind the selected tab.
                    AnimatedPositioned(
                      duration: duration,
                      curve: AppMotion.slideCurve, // together with the page
                      left: index * slot + (slot - _pillWidth) / 2,
                      top: 0,
                      bottom: 0,
                      width: _pillWidth,
                      child: const RepaintBoundary(
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            color: AppColors.sun,
                            shape: StadiumBorder(
                              side: BorderSide(
                                color: AppColors.borderStrong,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < _tabs.length; i++)
                          Expanded(
                            child: _Tab(
                              icon: _tabs[i].$1,
                              label: _tabs[i].$2,
                              selected: i == index,
                              onTap: () => onTap(i),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _Tab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.brandPrimary : AppColors.textSecondary;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 24, color: color),
              const SizedBox(height: 2),
              Text(label, style: AppText.caption.copyWith(color: color)),
            ],
          ),
        ),
      ),
    );
  }
}
