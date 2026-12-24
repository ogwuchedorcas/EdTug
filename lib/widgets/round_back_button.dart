import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// v3 "Button/Back": a 44 px dark circle with a white chevron.
class RoundBackButton extends StatelessWidget {
  const RoundBackButton({super.key});

  static const double size = 44;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceInverse,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => Navigator.of(context).maybePop(),
        child: const SizedBox(
          width: size,
          height: size,
          child: Icon(
            Icons.chevron_left_rounded,
            color: AppColors.textInverse,
            size: 26,
          ),
        ),
      ),
    );
  }
}
